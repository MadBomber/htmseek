require "test_helper"
require "support/shelves"
require "htmseek/http"

# What the reading and importing jobs do when things go wrong in other ways
class CheckAndImportJobsTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include Shelves

  setup { @source = make_source }

  def import_raising(error)
    DocumentImport.stub(:new, ->(_) { Object.new.tap { |one| one.define_singleton_method(:call) { raise error } } }) { ImportNextDocumentJob.perform_now }
  end

  test "a failure that is no matter of the source is noted and raised again" do
    reading = @source.add_reading({})

    Htmseek::Shelf.stub(:reach!, -> { raise ArgumentError, "odd" }) do
      assert_raises(ArgumentError) { ReadSourceJob.new.perform(@source.collection_id, reading.id) }
    end
    assert_equal [ "failed", "ArgumentError: odd" ], reading.refresh.then { [ it.state, it.error ] }
  end

  test "a server that wants to be left alone for two days is not asked before, also where the plugin raised an error of its own over it" do
    reading = @source.add_reading({})
    refused = lambda do
      raise Htmseek::Http::Trouble.new("the server answered 503", wait: 2.days.to_i)
    rescue Htmseek::Http::Trouble
      raise Htmseek::Unavailable, "It could not be read"
    end

    freeze_time do
      Htmseek::Shelf.stub(:reach!, refused) { ReadSourceJob.new.perform(@source.collection_id, reading.id) }
      assert_equal [ "failed", "It could not be read", 2.days.from_now ], [ *reading.refresh.values.values_at(:state, :error), @source.refresh.next_read_at ]
    end
  end

  test "what a reading brought before it broke off is imported" do
    reading = @source.add_reading({})
    broken  = ->(*, **) { reading.this.update(added: 1) && reading.refresh && raise(ArgumentError, "odd") }

    Reading.stub(:[], reading) do
      reading.stub(:take, broken) { assert_raises(ArgumentError) { ReadSourceJob.new.perform(@source.collection_id, reading.id) } }
    end
    assert_enqueued_jobs 1, only: ImportNextDocumentJob
  end

  test "a reading with nothing new asks for no import" do
    reading = @source.add_reading({})

    ReadSourceJob.perform_now(@source.collection_id, reading.id)
    assert_predicate reading.refresh, :finished?
    assert_no_enqueued_jobs only: ImportNextDocumentJob
  end

  test "an outage holds the queue after the document is put back" do
    document = make_document(1)

    HTM::Jobs::Failure.stub(:outage?, true) do
      HTM::Jobs::Failure.stub(:temporary?, true) { import_raising(RuntimeError.new("the model is gone")) }
    end
    assert_equal [ "waiting", 1, "the model is gone" ], [ state_of(document.refresh), document.attempts, document.error ]
    assert_equal "the model is gone", ImportQueue.current.trouble
  end

  test "after a failed last document the enrichers are still asked" do
    document = make_document(1)

    import_raising(ArgumentError.new("bad"))
    assert_equal [ "failed", "ArgumentError: bad" ], [ state_of(document.refresh), document.error ]
    assert_enqueued_with(job: FindEnrichingJob)
    assert_no_enqueued_jobs only: ImportNextDocumentJob
  end

  test "a document whose source was removed during the import is no trouble" do
    document = make_document(1)
    DocumentImport.stub(:new, ->(_) { Object.new.tap { |one| one.define_singleton_method(:call) { document.this.delete; raise Sequel::NoExistingObject, "gone" } } }) { ImportNextDocumentJob.perform_now }

    assert_enqueued_with(job: FindEnrichingJob)
  end

  test "with nothing to import nothing else is asked for" do
    ImportNextDocumentJob.perform_now

    assert_no_enqueued_jobs
  end

  test "a job that comes after its reading was given up reads nothing" do
    reading = @source.add_reading(created_at: 2.hours.ago)
    Reading.release_lost

    Htmseek::Shelf.stub(:reach!, -> { flunk "it was read" }) { ReadSourceJob.perform_now(@source.collection_id, reading.id) }
    assert_equal [ "failed", "The job that should read it never came" ], reading.refresh.then { [ it.state, it.error ] }
  end
end
