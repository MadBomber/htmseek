require "test_helper"

# What the reading and importing jobs do when things go wrong in other ways
class CheckAndImportJobsTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  setup { @source = make_source }

  def import_raising(error)
    DocumentImport.stub(:check_models!, nil) do
      DocumentImport.stub(:new, ->(_) { Object.new.tap { |one| one.define_singleton_method(:call) { raise error } } }) { ImportNextArticleJob.perform_now }
    end
  end

  test "a failure that is no matter of the source is noted and raised again" do
    reading = @source.add_reading({})

    Htmseek::Pubmed::Feed.stub(:fetch, ->(_) { raise ArgumentError, "odd" }) do
      assert_raises(ArgumentError) { CheckFeedJob.new.perform(@source.collection_id, reading.id) }
    end
    assert_equal [ "failed", "ArgumentError: odd" ], reading.refresh.then { [ it.state, it.error ] }
  end

  test "a reading with nothing new asks for no import" do
    reading = @source.add_reading({})

    Htmseek::Pubmed::Feed.stub(:fetch, feed_xml) { CheckFeedJob.perform_now(@source.collection_id, reading.id) }
    assert_predicate reading.refresh, :finished?
    assert_no_enqueued_jobs only: ImportNextArticleJob
  end

  test "an outage holds the queue after the document is put back" do
    document = make_document(1)

    HTM::Jobs::Failure.stub(:outage?, true) do
      HTM::Jobs::Failure.stub(:temporary?, true) { import_raising(RuntimeError.new("the model is gone")) }
    end
    assert_equal [ "waiting", 1, "the model is gone" ], document.refresh.then { [ it.state, it.attempts, it.error ] }
    assert_equal "the model is gone", ImportQueue.current.trouble
  end

  test "after a failed last document PubMed is still asked for more" do
    document = make_document(1)

    import_raising(ArgumentError.new("bad"))
    assert_equal [ "failed", "ArgumentError: bad" ], document.refresh.then { [ it.state, it.error ] }
    assert_enqueued_with(job: TagWithMeshJob)
    assert_enqueued_with(job: AddAffiliationsJob)
    assert_no_enqueued_jobs only: ImportNextArticleJob
  end

  test "a document whose source was removed during the import is no trouble" do
    document = make_document(1)
    DocumentImport.stub(:check_models!, nil) do
      DocumentImport.stub(:new, ->(_) { Object.new.tap { |one| one.define_singleton_method(:call) { document.this.delete; raise Sequel::NoExistingObject, "gone" } } }) { ImportNextArticleJob.perform_now }
    end

    assert_enqueued_with(job: TagWithMeshJob)
  end

  test "nothing to import asks no model" do
    DocumentImport.stub(:check_models!, -> { flunk "the models were asked" }) { ImportNextArticleJob.perform_now }

    assert_no_enqueued_jobs
  end
end
