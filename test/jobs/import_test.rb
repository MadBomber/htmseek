require "test_helper"

# Reading feeds and importing articles, without PubMed, a model or a memory
class ImportTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  setup do
    @source   = make_source
    @document = make_document(1)
  end

  # Imports the next document with +import+ in the place of HTM
  def import_next(models: -> { }, &import)
    stand_in = Struct.new(:document) { define_method(:call) { import.call(document) } }
    DocumentImport.stub(:check_models!, models) { DocumentImport.stub(:new, ->(document) { stand_in.new(document) }) { ImportNextArticleJob.perform_now } }
    @document.refresh
  end

  test "a document is imported, and PubMed is asked for more" do
    import_next { [ 42 ] }
    assert_predicate @document, :imported?
    assert_enqueued_with(job: TagWithMeshJob)
    assert_enqueued_with(job: AddAffiliationsJob)
  end

  test "while articles wait, the next is asked for" do
    make_document(2)
    import_next { 42 }
    assert_enqueued_with(job: ImportNextArticleJob)
  end

  test "without the models no article is touched and the queue waits" do
    import_next(models: -> { raise Htmseek::Crew::Model::Unreachable, "LM Studio does not answer" }) { flunk }
    assert_equal [ "waiting", 0 ], [ @document.state, @document.attempts ]
    assert_predicate ImportQueue.current, :held?
    import_next { flunk }
    travel(6.minutes) { import_next { 42 } }
    assert_predicate @document, :imported?
    assert_nil ImportQueue.current.trouble
  end

  test "what may pass is tried three times, then the article failed" do
    2.times { import_next { raise DocumentImport::Unfinished, "Not finished: tags" } && assert_predicate(@document, :waiting?) }
    import_next { raise DocumentImport::Unfinished, "Not finished: tags" }
    assert_equal [ "failed", "Unfinished: Not finished: tags" ], [ @document.state, @document.error ]
  end

  test "what will not pass fails at once" do
    import_next { raise HTM::ValidationError, "too long" }
    assert_predicate @document, :failed?
  end

  test "a feed is read and its articles queued" do
    stub_request(:get, @source.where).to_return(body: feed_xml(1, 2))
    reading = @source.check
    perform_enqueued_jobs(only: CheckFeedJob)
    assert_equal [ "finished", 1, 1 ], reading.refresh.then { [ it.state, it.present, it.added ] }
    assert_enqueued_with(job: ImportNextArticleJob)
  end

  test "a feed that cannot be read says so" do
    [ { status: 500 }, { body: "<html><p>no" } ].each do |answer|
      stub_request(:get, @source.where).to_return(**answer)
      reading = @source.check
      perform_enqueued_jobs(only: CheckFeedJob)
      assert_predicate reading.refresh, :failed?
      assert_match "PubMed could not be read", reading.error
    end
  end

  test "the trouble is over as soon as the models answer again" do
    ImportQueue.hold("LM Studio does not answer")
    during = :not_run
    travel(6.minutes) { import_next { during = ImportQueue.current.trouble; 42 } }

    assert_nil during
  end

  test "the note on MeSH speaks of a rest only if there is one" do
    job = TagWithMeshJob.new

    assert_equal "Every article has its headings.", job.send(:report, 2, 2)
    assert_match(/\A1 of 2 articles/, job.send(:report, 1, 2))
  end

  test "every minute the feeds that are due are read and a stalled import goes on" do
    @source.update(next_read_at: 1.minute.ago)
    TickJob.perform_now
    assert_enqueued_with(job: CheckFeedJob)
    assert_enqueued_with(job: ImportNextArticleJob)
    @document.update(state: "importing")
    clear_enqueued_jobs
    TickJob.perform_now
    assert_no_enqueued_jobs
  end
end
