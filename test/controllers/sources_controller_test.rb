require "test_helper"

class SourcesControllerTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  URL = "https://pubmed.ncbi.nlm.nih.gov/rss/search/abc/?limit=100"

  setup do
    sign_in
    @collection = make_collection("Sleep")
  end

  def add(**given)
    post collection_sources_path(@collection), params: { source: { kind: "pubmed", name: "Naps", where: URL, every_hours: 24, limit: 10, **given } }
  end

  test "a new source is read at once" do
    assert_enqueued_with(job: CheckFeedJob) { add }
    follow_redirect!
    assert_select "h1", "Naps"
    assert_select "td", /Waits to be read/
    assert_equal [ 10, "manual" ], Source.first(name: "Naps").then { [ it.limit, it.last_reading.trigger ] }
  end

  test "a wrong address is explained" do
    add(where: "https://example.org/rss")
    assert_response :unprocessable_content
    assert_select ".errors li", /must be a PubMed search feed/
  end

  test "every kind that is installed is offered, and one that is not is not" do
    get new_collection_source_path(@collection)
    assert_select "nav.kinds a", "PubMed"
    assert_select "label", "RSS link from PubMed"
    get new_collection_source_path(@collection, kind: "shelf")
    assert_select "input[name='source[kind]'][value=shelf]"
    get new_collection_source_path(@collection, kind: "waves")
    assert_select ".empty"
  end

  test "it is changed" do
    source = @source = make_source
    patch collection_source_path(@collection, source), params: { source: { name: "Other", limit: 5 } }
    assert_equal [ "Other", 5 ], source.refresh.then { [ it.name, it.limit ] }
    patch collection_source_path(@collection, source), params: { source: { name: "" } }
    assert_response :unprocessable_content
    assert_select "h1", "Change Other"
  end

  test "the pages show each source and what became of its documents" do
    source = @source = make_source
    %w[imported waiting failed importing].each_with_index { |state, n| make_document(n, title: "<b>T#{n}</b>", state:, started_at: Time.current, error: "why", address: "javascript:alert(1)") }
    source.add_reading({}).fail_with("PubMed could not be read")
    [ collection_sources_path(@collection), collection_source_path(@collection, source), edit_collection_source_path(@collection, source) ].each do |path|
      get path
      assert_response :success
      assert_no_match(/<b>T|javascript:/, response.body)
    end
    get collection_sources_path(@collection)
    assert_select ".last.bad", /PubMed could not be read/
  end

  test "pause, go on, try again, read, remove" do
    source = @source = make_source
    post collection_source_pause_path(@collection, source)
    assert_predicate source.refresh, :paused?
    delete collection_source_pause_path(@collection, source)
    assert_not source.refresh.paused?
    failed = make_document(1, state: "failed", attempts: 3)
    post collection_source_retry_path(@collection, source)
    assert_equal [ "waiting", 0 ], failed.refresh.then { [ it.state, it.attempts ] }
    post collection_source_readings_path(@collection, source)
    assert_predicate source.last_reading, :queued?
    delete collection_source_path(@collection, source)
    assert_empty @collection.sources_dataset.all
  end

  test "before a source is removed one reads what becomes of its documents" do
    own, other = [ { kind: "shelf", where: "main" }, { kind: "pubmed", where: URL } ].map { Source.create(collection_id: @collection.id, name: it[:kind], every_hours: 24, **it) }
    Document.receive(own, "ferns", Htmseek::Document.new(title: "Ferns", text: "Shade."))
    get edit_collection_source_path(@collection, own)
    assert_select ".remove p", /Its 1 document will be removed with it, from the memory too/
    delete collection_source_path(@collection, own)
    assert_equal "shelf was removed, and its 1 document with it.", flash[:notice]
    get edit_collection_source_path(@collection, other)
    assert_select ".remove p", /Its documents stay in the collection/
    delete collection_source_path(@collection, other)
    assert_equal "pubmed was removed. Its documents stay in the collection.", flash[:notice]
  end

  test "a source of another collection is not there" do
    other = make_source(collection: make_collection)
    [ [ :get, collection_source_path(@collection, other) ], [ :post, collection_source_pause_path(@collection, other) ], [ :delete, collection_source_path(@collection, other) ] ].each do |verb, path|
      process verb, path
      assert_response :not_found
    end
    assert_not other.refresh.paused?
  end

  test "a source whose plugin is gone is shown and can be removed, but is never read" do
    source = make_source
    HTM.db[:htmseek_sources].where(id: source.id).update(kind: "gone", next_read_at: 1.hour.ago)
    [ collection_sources_path(@collection), collection_source_path(@collection, source), edit_collection_source_path(@collection, source) ].each do |path|
      get path
      assert_response :success
    end
    get collection_sources_path(@collection)
    assert_select ".bad", "plugin not installed"
    assert_no_enqueued_jobs(only: CheckFeedJob) do
      TickJob.perform_now
      post collection_source_readings_path(@collection, source)
    end
    assert_empty source.readings_dataset.all
    delete collection_source_path(@collection, source)
    assert_empty @collection.sources_dataset.all
  end
end
