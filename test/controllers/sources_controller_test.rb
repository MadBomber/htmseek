require "test_helper"
require "support/shelves"
require "support/queries"

class SourcesControllerTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper
  include Shelves
  include Queries

  setup do
    sign_in
    @collection = make_collection("Sleep")
  end

  def add(**given)
    post collection_sources_path(@collection), params: { source: { kind: "catalogue", name: "Naps", where: "naps", every_minutes: 1440, limit: 10, **given } }
  end

  test "a plugin that is in the bundle and was not loaded is named where the sources are, with the reason" do
    Htmseek::Plugins.stub(:idle, {}) { get collection_sources_path(@collection) }
    assert_select ".notice.bad", 0
    Htmseek::Plugins.stub(:idle, { "web" => "htmseek-web is installed and not loaded: HTMSEEK_PLUGINS leaves it out (-web). Its sources are not read." }) { get collection_sources_path(@collection) }
    assert_response :success
    assert_select ".notice.bad", "htmseek-web is installed and not loaded: HTMSEEK_PLUGINS leaves it out (-web). Its sources are not read."
  end

  test "a new source is read at once" do
    assert_enqueued_with(job: ReadSourceJob) { add }
    follow_redirect!
    assert_select "h1", "Naps"
    assert_select "td", /Waits to be read/
    assert_equal [ 10, "manual" ], Source.first(name: "Naps").then { [ it.limit, it.last_reading.trigger ] }
  end

  test "a source says how many of its documents are found as another one" do
    one, two = %w[main other].map { attach_shelf(where: it) }
    { "main" => one, "other" => two }.each do |where, source|
      Htmseek::Shelf.items(where)["compost-#{where}"] = { title: "Compost", text: "All about compost." }
      read(source)
    end
    get collection_sources_path(@collection)

    assert_select "#source_#{two.id} td", /1 found as another with the same text/
    assert_select "#source_#{one.id}", { text: /found as another/, count: 0 }
  end

  test "a wrong address is explained" do
    add(where: "https://example.org/rss")
    assert_response :unprocessable_content
    assert_select ".errors li", /name of a shelf is one word/
  end

  test "every kind that is installed is offered, and one that is not is not" do
    get new_collection_source_path(@collection)
    assert_select "nav.kinds a", "Catalogue"
    get new_collection_source_path(@collection, kind: "shelf")
    assert_select "label", "Name of the shelf"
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
    %i[stored waiting failed storing].each_with_index { |now, n| make_document(n, title: "<b>T#{n}</b>", now:, error: "why", address: "javascript:alert(1)") }
    source.add_reading({}).fail_with("It could not be read")
    [ collection_sources_path(@collection), collection_source_path(@collection, source), edit_collection_source_path(@collection, source) ].each do |path|
      get path
      assert_response :success
      assert_no_match(/<b>T|javascript:/, response.body)
    end
    get collection_sources_path(@collection)
    assert_select ".last.bad", /It could not be read/
  end

  test "a queue that no worker takes is named on the page" do
    make_document 1, source: make_source
    SolidQueue::Process.create!(kind: "Worker", name: "worker-1", pid: 1, last_heartbeat_at: Time.current, metadata: { queues: "import,feeds,solid_queue_recurring" })
    get collection_sources_path(@collection)
    assert_select "#queue-title", "Nobody does a part of the work"
    assert_select ".queue code", "htm"
  end

  test "the pages show how many documents wait at each step, are done with it and failed" do
    source = @source = make_source
    %i[stored waiting waiting failed].each_with_index { |now, n| make_document(n, now:, error: "too long") }
    [ collection_sources_path(@collection), collection_source_path(@collection, source) ].each do |path|
      get path
      assert_equal %w[2 1 1], css_select("#steps tr[data-step=store] td.num").map(&:text)
      assert_equal %w[0 1 0], css_select("#steps tr[data-step=tags] td.num").map(&:text)
    end
    assert_select "td", "Stored"
    assert_select "td", "too long"
  end

  test "pause, go on, try again, read, remove" do
    source = @source = make_source
    post collection_source_pause_path(@collection, source)
    assert_predicate source.refresh, :paused?
    delete collection_source_pause_path(@collection, source)
    assert_not source.refresh.paused?
    failed = make_document(1, now: :failed, attempts: 3)
    post collection_source_retry_path(@collection, source)
    assert_equal [ "waiting", 0 ], [ state_of(failed), failed.refresh.attempts ]
    post collection_source_readings_path(@collection, source)
    assert_predicate source.last_reading, :queued?
    delete collection_source_path(@collection, source)
    assert_empty @collection.sources_dataset.all
  end

  test "before a source is removed one reads what becomes of its documents" do
    own, other = [ { kind: "shelf", where: "main" }, { kind: "catalogue", where: "naps" } ].map { Source.create(collection_id: @collection.id, name: it[:kind], every_hours: 24, **it) }
    Document.receive(own, "ferns", Htmseek::Document.new(title: "Ferns", text: "Shade."))
    get edit_collection_source_path(@collection, own)
    assert_select ".remove p", /Its 1 document will be removed with it, from the memory too/
    delete collection_source_path(@collection, own)
    assert_equal "shelf was removed, and its 1 document with it.", flash[:notice]
    get edit_collection_source_path(@collection, other)
    assert_select ".remove p", /Its documents stay in the collection/
    delete collection_source_path(@collection, other)
    assert_equal "catalogue was removed. Its documents stay in the collection.", flash[:notice]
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
    assert_no_enqueued_jobs(only: ReadSourceJob) do
      TickJob.perform_now
      post collection_source_readings_path(@collection, source)
    end
    assert_empty source.readings_dataset.all
    delete collection_source_path(@collection, source)
    assert_empty @collection.sources_dataset.all
  end

  test "a source has a choice of its own of what becomes of documents, or goes by the settings" do
    @source = attach_shelf
    patch collection_source_path(@collection, @source), params: { source: { own_settings: { when_deleted: "keep", when_changed: "" } } }
    assert_equal [ "keep", nil ], @source.refresh.overrides.to_h.values_at("when_deleted", "when_changed")
    get collection_sources_path(@collection)
    assert_select "td", /keep\s+set here/
    get edit_collection_source_path(@collection, @source)
    assert_select "select[name='source[own_settings][when_deleted]'] option[selected]", "keep"
    patch collection_source_path(@collection, @source), params: { source: { own_settings: { when_deleted: "burn" } } }
    assert_response :unprocessable_content
  end

  test "a held reading asks, and is decided once" do
    @source = attach_shelf
    put(ferns: "Shade.", hostas: "Slugs.")
    read
    books.clear
    held = read
    [ collection_sources_path(@collection), collection_source_path(@collection, @source) ].each do |path|
      get path
      assert_select ".notice", /2 documents of Shelf main were not there/
    end
    delete collection_source_loss_path(@collection, @source), params: { reading: held.id - 1 }
    assert_match(/newer reading/, flash[:notice])
    delete collection_source_loss_path(@collection, @source), params: { reading: held.id }
    assert_equal "kept", held.refresh.decision

    post collection_source_loss_path(@collection, @source), params: { reading: read.id }
    assert_equal "2 documents will be taken for gone. That may take some minutes.", flash[:notice]
    assert_not_predicate book("ferns"), :forgotten?, "a job does that"
    get collection_source_path(@collection, @source)
    assert_select ".notice", /2 still to be taken for gone/
    perform_enqueued_jobs(only: ForgetLossesJob)
    assert_predicate book("ferns"), :forgotten?
    get collection_source_path(@collection, @source)
    assert_select ".notice", { text: /still to be taken for gone/, count: 0 }
    post collection_source_loss_path(@collection, @source), params: { reading: held.id }
    assert_match(/newer reading/, flash[:notice])
  end

  test "the slower of two administrators is told that somebody was quicker" do
    @source = attach_shelf
    put(ferns: "Shade.", hostas: "Slugs.")
    read
    books.clear
    held  = read
    whole = Source.instance_method(:held_reading)
    Source.define_method(:held_reading) { whole.bind_call(self).tap { it&.dismiss(by: "quicker@example.org") } }
    post collection_source_loss_path(@collection, @source), params: { reading: held.id }

    assert_equal "Somebody else has decided about it already. Nothing was changed.", flash[:notice]
    assert_no_enqueued_jobs(only: ForgetLossesJob)
  ensure
    Source.define_method(:held_reading, whole)
  end

  test "what was not taken is listed with the reason, and can be asked for again" do
    @source = make_source
    entries = %w[<b>scan</b> old].map { Htmseek::Entry.new(key: it, stamp: "1") }
    Refusal.note(@source.id, entries.map { Htmseek::Reading::Refused.of(it, "skip", "no text in it", before: nil, now: Time.current) })
    get collection_source_path(@collection, @source)
    assert_select "#refused h2", "2 documents not taken"
    assert_select "#refused td", "<b>scan</b>"
    assert_select "#refused td", "Nothing to keep: no text in it"

    assert_enqueued_with(job: ReadSourceJob) { delete collection_source_refusals_path(@collection, @source) }
    assert_match(/asked for them again/, flash[:notice])
    get collection_source_path(@collection, @source)
    assert_select "#refused", count: 0
  end

  test "each enricher is shown with what it covers and why it runs, and can be asked again" do
    garden  = @collection = make_collection("Beds", domain: "garden")
    @source = attach_shelf
    put(ferns: "Shade.")
    read
    get collection_sources_path(garden)
    assert_select "#enricher-watering", /0 of 1 document, 1 waiting.*Runs here because/m
    assert_enqueued_with(job: FindEnrichingJob) { patch collection_enricher_path(garden, "watering") }
    patch collection_enricher_path(garden, "nothing")
    assert_response :not_found
  end

  test "where no enricher runs the page says so" do
    Htmseek::Enriching.stub(:all, []) { get collection_sources_path(@collection) }
    assert_select "#enrichers", /None runs in this collection/
  end

  test "how much the pages list is a setting" do
    @source = make_source
    2.times { |n| make_document(n, now: :failed, error: "why") && @source.add_reading({}).fail_with("no") }
    { latest_documents_shown: 0, readings_shown: 1, failures_shown: 1 }.each { |key, count| Htmseek::Settings.set("core", key.to_s, count, by: "ann@example.org") }
    get collection_sources_path(@collection)
    assert_select ".latest li", 0
    get collection_source_path(@collection, @source)
    assert_select "td.bad:not(.num)", 1
    assert_select "td", { text: "why", count: 1 }
    assert_select "h2", "2 documents failed"
  end

  test "of very many documents the newest 500 are drawn, and all are counted" do
    @source = attach_shelf
    documents = 600.times.map { { collection_id: @collection.id, kind: "shelf", key: it.to_s, title: "Book #{it}", created_at: Time.current, updated_at: Time.current } }
    ids = HTM.db[:htmseek_documents].returning(:id).multi_insert(documents, return: :primary_key)
    HTM.db[:htmseek_listings].multi_insert(ids.map { { source_id: @source.id, document_id: it, last_seen_at: Time.current } })
    get collection_source_path(@collection, @source)
    assert_select ".strip .band", 500
    assert_select "details.listed li", 500 # what their tooltips say, for who has no mouse
    assert_equal css_select(".strip .band").first["data-tip"], css_select("details.listed li").first.text
    assert_select "h2", "The newest 500 of 600 documents"
    assert_select ".legend li", text: "in HTMseek: 600"
  end

  test "documents without a date come after those with one" do
    @source = attach_shelf
    rows = 510.times.map do |n|
      { collection_id: @collection.id, kind: "shelf", key: n.to_s, title: n < 20 ? "Dated #{n}" : "Undated #{n}",
        date: (Date.new(2020, 1, 1) + n if n < 20), created_at: Time.current, updated_at: Time.current }
    end
    ids = HTM.db[:htmseek_documents].multi_insert(rows, return: :primary_key)
    HTM.db[:htmseek_listings].multi_insert(ids.map { { source_id: @source.id, document_id: it, last_seen_at: Time.current } })
    get collection_source_path(@collection, @source)
    titles = css_select(".strip .band").map { it["data-tip"] }
    assert_equal 500, titles.size
    assert_equal (0...20).map { "Dated #{it}" }.reverse, titles.first(20).map { it[/\ADated \d+/] }
  end

  test "the list of the sources asks as much for five as for one" do
    add = ->(where) { attach_shelf(where:).tap { it.add_reading({}).fail_with("no") } }
    add.call("main")
    one = queries { get collection_sources_path(@collection) }.size
    %w[attic cellar shed hall].each(&add)
    assert_equal one, queries { get collection_sources_path(@collection) }.size
  end

  test "what a person and what a source forgot is shown, the last three" do
    @source = attach_shelf
    get collection_sources_path(@collection)
    assert_select "#forgotten p", "Nothing was forgotten."
    assert_select "#forgotten a", 0
    put(a: "One.", b: "Two.", c: "Three.", d: "Four.")
    read
    store = Htmseek::Memory::Store.new(@collection)
    store.forget(book("a"), by: "ann@example.org")
    store.forget(book("b"), by: @source.signature)
    %w[c d].each { store.forget(book(it), by: "ann@example.org") }
    HTM.db[:htmseek_documents].where(id: book("a").id).update(forgotten_at: 1.day.ago)
    get collection_sources_path(@collection)
    assert_select "#forgotten p", /4 documents taken out of the memory.*The last 3/m
    assert_select "#forgotten a[href=?]", "/c/#{@collection.slug}#/forgotten"
    assert_select "#forgotten li", 3
    assert_select "#forgotten li", /B.*by Shelf main/m
    assert_select "#forgotten li", { text: /ann@example.org/, count: 2 }
  end

  test "beside what goes on one gets to the jobs of the collection" do
    get collection_sources_path(@collection)
    assert_select "a[href=?]", "/jobs?collection=sleep", "See the jobs"
  end

  test "who is no administrator does not ask an enricher about everything again" do
    @collection = make_collection("Beds", domain: "garden")
    attach_shelf
    sign_in_as_somebody
    get collection_sources_path(@collection)
    assert_select "#enricher-watering"
    assert_select "#enrichers button", 0
    assert_no_enqueued_jobs(only: FindEnrichingJob) { patch collection_enricher_path(@collection, "watering") }
    assert_response :forbidden
  end

  # @return [Array<Array(Symbol, String)>] what only an administrator may do with the source
  def reserved
    own = collection_source_path(@collection, @source)
    [ [ :get, new_collection_source_path(@collection) ], [ :post, collection_sources_path(@collection) ], [ :get, "#{own}/edit" ], [ :patch, own ], [ :delete, own ],
      [ :post, "#{own}/loss" ], [ :delete, "#{own}/loss" ] ]
  end

  def sign_in_as_somebody
    delete session_path
    User.create!(email_address: "other@example.org", password: "long enough", admin: false)
    post session_path, params: { email_address: "other@example.org", password: "long enough" }
  end

  test "who is no administrator reads, pauses and goes on, but changes no source" do
    @source = attach_shelf
    put(ferns: "Shade.", hostas: "Slugs.")
    read
    books.clear
    held = read
    sign_in_as_somebody
    reserved.each do |verb, path|
      process verb, path, params: { reading: held.id, source: { name: "Mine" } }
      assert_response :forbidden, "#{verb} #{path}"
      assert_select ".empty h2", "For administrators"
    end
    assert_equal [ "Shelf main", nil, 1 ], [ @source.refresh.name, held.refresh.decision, @collection.sources_dataset.count ]

    [ collection_sources_path(@collection), collection_source_path(@collection, @source) ].each do |path|
      get path
      assert_response :success
      assert_select "a[href$='/new'], a[href$='/edit'], form[action$='/loss']", 0
      assert_select ".notice", /An administrator can say/
    end
    post collection_source_pause_path(@collection, @source)
    assert_predicate @source.refresh, :paused?
    delete collection_source_pause_path(@collection, @source)
    assert_not @source.refresh.paused?
    assert_enqueued_with(job: ReadSourceJob) { post collection_source_readings_path(@collection, @source) }
  end

  test "a visitor may do nothing of it" do
    @source = attach_shelf
    delete session_path
    own = collection_source_path(@collection, @source)
    [ *reserved, [ :get, own ], [ :post, "#{own}/readings" ], [ :post, "#{own}/pause" ], [ :delete, "#{own}/pause" ] ].each do |verb, path|
      process verb, path
      assert_redirected_to new_session_path, "#{verb} #{path}"
    end
    assert_empty @source.readings_dataset.all
  end

  test "the page says who holds the work of the models" do
    SolidQueue::Process.create!(kind: "Worker", name: "worker", pid: 1, last_heartbeat_at: Time.current, metadata: { queues: "*" })
    ImportQueue.hold_for(User.find_by!(email_address: "me@example.org"))
    get collection_sources_path(make_source.collection)
    assert_select "#queue-title", "The work of the models is held"
    assert_select ".queue", /me@example.org holds it/
  end
end
