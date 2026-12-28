require "test_helper"

# Reading feeds and importing articles, without PubMed, a model or a memory
class ImportTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  setup do
    @source   = make_source
    @document = make_document(1)
  end

  STORES = ->(document) { document.versions.last.current! }

  # Imports what waits with +import+ in the place of HTM
  def import_next(&import)
    stand_in = Struct.new(:document) { define_method(:call) { import.call(document) } }
    DocumentImport.stub(:new, ->(document) { stand_in.new(document) }) { ImportNextDocumentJob.perform_now }
    @document.refresh
  end

  test "a document is imported, and the enrichers are asked" do
    import_next(&STORES)
    assert_equal [ true, nil ], [ @document.stored?, @document.started_at ]
    assert_enqueued_with(job: FindEnrichingJob)
  end

  test "one job takes some documents, and asks for another when more wait" do
    ImportNextDocumentJob::AT_ONCE.times { make_document(it + 2) }
    import_next(&STORES)
    assert_equal 1, Document.waiting.where(collection_id: @collection.id).count
    assert_enqueued_with(job: ImportNextDocumentJob)
  end

  test "without the database no document is touched and the queue waits" do
    import_next { raise Sequel::PoolTimeout, "no connection" }
    assert_equal [ "waiting", 1 ], [ state_of(@document), @document.attempts ]
    assert_predicate ImportQueue.current, :held?
    import_next { flunk }
    travel(6.minutes) { import_next(&STORES) }
    assert_predicate @document, :stored?
    assert_nil ImportQueue.current.trouble
  end

  test "what may pass is tried three times, then the article failed" do
    tries = 0
    import_next { (tries += 1) && raise(IOError, "broken pipe") }
    assert_equal [ 3, "failed", "IOError: broken pipe" ], [ tries, state_of(@document), @document.error ]
  end

  test "how often it is tried is a setting" do
    Htmseek::Settings.set("core", "import_tries", 1, by: "ann@example.org")
    import_next { raise IOError, "broken pipe" }
    assert_equal "failed", state_of(@document)
  end

  test "what will not pass fails at once" do
    import_next { raise HTM::ValidationError, "too long" }
    assert_equal "failed", state_of(@document)
  end

  test "a feed is read and its articles queued" do
    stub_request(:get, @source.where).to_return(body: feed_xml(1, 2))
    reading = @source.check
    perform_enqueued_jobs(only: ReadSourceJob)
    assert_equal [ "finished", 1, 1 ], reading.refresh.then { [ it.state, it.present, it.added ] }
    assert_enqueued_with(job: ImportNextDocumentJob)
  end

  test "a feed that cannot be read says so" do
    [ { status: 500 }, { body: "<html><p>no" } ].each do |answer|
      stub_request(:get, @source.where).to_return(**answer)
      reading = @source.check
      perform_enqueued_jobs(only: ReadSourceJob)
      assert_predicate reading.refresh, :failed?
      assert_match "PubMed could not be read", reading.error
    end
  end

  test "every minute the feeds that are due are read and a stalled import goes on" do
    @source.update(next_read_at: 1.minute.ago)
    TickJob.perform_now
    assert_enqueued_with(job: ReadSourceJob)
    assert_enqueued_with(job: ImportNextDocumentJob)
    @document.update(started_at: Time.current)
    clear_enqueued_jobs
    TickJob.perform_now
    assert_no_enqueued_jobs
  end
end
