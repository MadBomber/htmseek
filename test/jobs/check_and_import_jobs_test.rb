require "test_helper"

# What the reading and importing jobs do when things go wrong in other ways
class CheckAndImportJobsTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  setup { @feed = make_feed }

  def waiting(pmid)
    Article.create!(pmid: pmid.to_s, title: "T", content: "C").tap { @feed.feed_articles.create!(article: it) }
  end

  def import_raising(error)
    PubmedImport.stub(:check_models!, nil) do
      PubmedImport.stub(:new, ->(_) { Object.new.tap { |one| one.define_singleton_method(:call) { raise error } } }) { ImportNextArticleJob.perform_now }
    end
  end

  test "a failure that is no matter of the feed is noted and raised again" do
    run = @feed.runs.create!

    PubmedFeed.stub(:fetch, ->(_) { raise ArgumentError, "odd" }) do
      assert_raises(ArgumentError) { CheckFeedJob.new.perform(run) }
    end
    assert_equal [ "failed", "ArgumentError: odd" ], run.reload.then { [ it.state, it.error ] }
    assert_not_nil run.started_at
  end

  test "a reading with nothing new asks for no import" do
    run = @feed.runs.create!

    PubmedFeed.stub(:fetch, feed_xml) { CheckFeedJob.perform_now(run) }
    assert_predicate run.reload, :finished?
    assert_no_enqueued_jobs only: ImportNextArticleJob
  end

  test "an outage holds the queue after the article is put back" do
    article = waiting(1)

    HTM::Jobs::Failure.stub(:outage?, true) do
      HTM::Jobs::Failure.stub(:temporary?, true) { import_raising(RuntimeError.new("the model is gone")) }
    end
    assert_equal [ "waiting", 1, "the model is gone" ], article.reload.then { [ it.state, it.attempts, it.error ] }
    assert_equal "the model is gone", ImportQueue.current.trouble
  end

  test "a failed last article still changes the memory, and PubMed is still asked for more" do
    article = waiting(1)

    import_raising(ArgumentError.new("bad"))
    assert_equal [ "failed", "ArgumentError: bad" ], article.reload.then { [ it.state, it.error ] }
    assert_equal 1, ImportQueue.revision
    assert_enqueued_with(job: TagWithMeshJob)
    assert_enqueued_with(job: AddAffiliationsJob)
    assert_no_enqueued_jobs only: ImportNextArticleJob
  end

  test "nothing to import asks no model" do
    PubmedImport.stub(:check_models!, -> { flunk "the models were asked" }) { ImportNextArticleJob.perform_now }

    assert_no_enqueued_jobs
  end
end
