require "test_helper"

# What was read of a document, and taking it out of the memory of its collection
class DocumentsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @fern = remember_document("1", title: "Ferns", text: "Ferns like shade.")
    @moss = remember_document("2", title: "Moss", text: "Moss likes water.")
  end

  teardown { Htmseek::Dataset.shelves.clear }

  def body = JSON.parse(response.body)
  def ask(path, collection = @collection) = get(at("/api/documents/#{path}", collection))
  def tell(path, collection = @collection) = post(at("/api/documents/#{path}", collection))
  def shown? = get(at("/api/articles/#{@fern.id}", @collection)) == 200

  test "every text that was read is kept, with a number and the time" do
    without_models { Htmseek::Memory::Store.new(@collection).store(@fern, Version.receive(@fern, "Ferns like deep shade.")) }
    Version.receive(@fern, "Ferns like it wet.")

    ask "#{@fern.id}/history"
    assert_equal [ [ 3, "new" ], [ 2, "current" ], [ 1, "former" ] ], body["versions"].map { it.values_at("number", "state") }
    assert_equal [ @source.name ], body["sources"]
    ask "#{@fern.id}/versions/1"
    assert_equal [ "Ferns like shade.", "former" ], body.values_at("text", "state")
    ask "#{@fern.id}/versions/9"
    assert_response :not_found
  end

  test "the views show the latest text that is in the memory" do
    without_models { Htmseek::Memory::Store.new(@collection).store(@fern, Version.receive(@fern, "Ferns like deep shade.")) }
    get at("/api/articles/#{@fern.id}", @collection)
    assert_equal [ [ "Ferns like deep shade." ] ], body["abstract"]
  end

  test "a stored facet that is no value breaks no view" do
    @fern.update(facets: { "journal" => [ { "a" => 1 } ], "enrichment" => { "x" => 1 } }, details: { "facet_notes" => [ "DOI was left out" ] })
    Htmseek::Dataset.shelves.clear
    %W[articles/#{@fern.id} names observatory/charts drawing].each { |path| get(at("/api/#{path}", @collection)) && assert_response(:success, path) }
    ask "#{@fern.id}/history"
    assert_equal [ "DOI was left out" ], body["notes"]
  end

  test "what was forgotten is gone at once, whatever other collections are doing" do
    sign_in
    assert_predicate self, :shown?
    waited = []
    Htmseek::Memory.stub(:forget_recalls, -> { waited << shown? }) { tell "#{@fern.id}/forget" }
    assert_equal [ false ], waited, "it is gone before anything else is done"
  end

  # The revision is raised every few seconds only, but not for this
  test "every view and every search answers anew after forgetting and after restoring" do
    sign_in
    seen = lambda do
      total, drawing, names = %w[results?q=shade drawing?q=shade names].map { |path| get(at("/api/#{path}", @collection)) && body }
      [ total["total"], drawing["documents"].pluck("title").include?("Ferns"), names.pluck("name").include?("Ferns") ]
    end
    assert_equal [ 1, true, true ], seen.call

    tell "#{@fern.id}/forget"
    assert_equal [ 0, false, false ], seen.call
    tell "#{@fern.id}/restore"
    assert_equal [ 1, true, true ], seen.call
  end

  test "the drawer and the list read no more than they show" do
    sign_in
    Htmseek::Dataset.stub(:for, ->(*) { flunk "It reads the whole collection." }) do
      assert_predicate self, :shown?
      %w[forget restore].each { tell("#{@fern.id}/#{it}") && assert_response(:success) }
      ask "forgotten"
      get at("/api/find?q=fern", @collection)
      assert_equal %w[Ferns], body["found"].pluck("name")
    end
  end

  test "the chart of a facet is empty before the first article, and there only for what is declared" do
    empty = make_collection("Empty")
    get at("/api/observatory/facets/room", empty)
    assert_response :not_found
    make_source("empty", collection: empty)
    get at("/api/observatory/facets/room", empty)
    assert_equal({ "rows" => [], "count" => 0, "once" => 0 }, body)
  end

  test "only who is signed in is offered to forget, and only when the settings say so" do
    ask "#{@fern.id}/history"
    assert_equal false, body["forget"]
    sign_in
    ask "#{@fern.id}/history"
    assert_equal true, body["forget"]
    Htmseek::Settings.stub(:get, false) do
      ask "#{@fern.id}/history"
      assert_equal false, body["forget"]
      tell "#{@fern.id}/forget"
      assert_response :forbidden
    end
    assert_predicate self, :shown?
  end

  test "a visitor forgets nothing" do
    [ -> { tell "#{@fern.id}/forget" }, -> { tell "#{@fern.id}/restore" }, -> { ask "forgotten" } ].each { it.call && assert_response(:unauthorized) }
    assert_not_predicate @fern.refresh, :forgotten?
  end

  test "whoever is signed in may forget and restore, not administrators only" do
    sign_in
    User.update_all(admin: false)
    tell "#{@fern.id}/forget"
    assert_response :success
    ask "forgotten"
    assert_equal 1, body["count"]
    tell "#{@fern.id}/restore"
    assert_response :success
  end

  test "a forgotten document is in the list and nowhere else, until it is restored" do
    sign_in
    assert_predicate self, :shown?
    tell "#{@fern.id}/forget"
    assert_equal({ "id" => @fern.id, "title" => "Ferns", "forgotten" => true }, body)
    assert_not_predicate self, :shown?
    ask "#{@fern.id}/history"
    assert_response :not_found
    ask "forgotten"
    assert_equal [ 1, [ [ @fern.id, "Ferns", "me@example.org" ] ] ], [ body["count"], body["documents"].map { it.values_at("id", "title", "by") } ]

    tell "#{@fern.id}/restore"
    assert_equal false, body["forgotten"]
    assert_predicate self, :shown?
    tell "#{@fern.id}/restore"
    assert_response :not_found
  end

  test "the forgotten come in pages, the last one first" do
    sign_in
    53.times { |number| make_document("old #{number}").update(forgotten_at: Time.current - number.minutes, forgotten_by: "me@example.org") }
    ask "forgotten"
    assert_equal [ 53, 1, 2, 50, "Article old 0" ], [ *body.values_at("count", "page", "pages"), body["documents"].size, body["documents"].first["title"] ]
    ask "forgotten?page=2"
    assert_equal [ "Article old 50", "Article old 51", "Article old 52" ], body["documents"].pluck("title")
    ask "forgotten?page=x"
    assert_equal 1, body["page"]
  end

  test "what no search finds of a source is counted, and only of a source that is here" do
    make_document("late")
    ask "unfound?source=#{@source.id}"
    assert_equal({ "listed" => 3, "failed" => 0, "waiting" => 1, "twins" => 0 }, body)
    [ [ "unfound?source=#{@source.id}", make_collection("Elsewhere") ], [ "unfound?source=x" ], [ "unfound" ] ].each { ask(*it) && assert_response(:not_found) }
  end

  test "to a visitor what is new here is not there in a private collection" do
    hidden = make_collection("Hidden", public: false)
    %w[find?q=fern documents/unfound?source=1 documents/forgotten].each do |path|
      private_one, missing = [ hidden.slug, "nowhere" ].map { |slug| get("/c/#{slug}/api/#{path}") && [ response.status, response.body ] }
      assert_equal [ missing, 404 ], [ private_one, private_one.first ], path
    end
  end

  test "a visitor may look for so many things, and it does not count as a step" do
    Htmseek::Settings.set("core", "visitor_steps", 1, by: "me@example.org")
    asked = %w[find?q=f find?q=fe results results?q=x].map { get at("/api/#{it}", @collection) }

    assert_equal [ 200, 429, 200, 429 ], asked
  end

  test "a visitor may open so many things in the drawer, counted by themselves" do
    Htmseek::Settings.set("core", "visitor_steps", 1, by: "me@example.org")
    asked = [ "articles/#{@fern.id}", "tags/0", "results", "find?q=f" ].map { get at("/api/#{it}", @collection) }
    assert_equal [ 200, 429, 200, 200 ], asked

    sign_in
    assert_equal [ 200, 200 ], Array.new(2) { get at("/api/articles/#{@fern.id}", @collection) }
  end

  test "a visitor learns no term that only a forgotten document has" do
    @collection.within { HTM::Models::NodeTag.link_names(node_id: @fern.node_id, names: %w[secret:garden]) }
    id = HTM.db[:tags].where(namespace: @collection.namespace, name: "secret:garden").get(:id)
    assert_equal 200, get(at("/api/tags/#{id}", @collection))

    Htmseek::Memory::Store.new(@collection).forget(@fern, by: "me@example.org")
    assert_equal 404, get(at("/api/tags/#{id}", @collection))
    assert_not_includes response.body, "garden"
  end

  test "where forgetting is not offered, what was forgotten can still be restored" do
    sign_in
    tell "#{@fern.id}/forget"
    Htmseek::Settings.set("core", "offer_forget", false, by: "me@example.org")
    tell "#{@fern.id}/restore"
    assert_response :success
    tell "#{@fern.id}/forget"
    assert_response :forbidden
  end

  test "who forgot it may have been its source" do
    sign_in
    Htmseek::Memory::Store.new(@collection).forget(@fern, by: "source:#{@source.id}")
    ask "forgotten"
    assert_equal [ @source.name ], body["documents"].map { it["by"] }
  end

  test "a document of another collection is not there" do
    sign_in
    other = make_collection("Elsewhere")
    [ -> { ask "#{@fern.id}/history", other }, -> { ask "#{@fern.id}/versions/1", other }, -> { tell "#{@fern.id}/forget", other }, -> { ask "x/history" } ].each { it.call && assert_response(:not_found) }
    ask "forgotten", other
    assert_equal 0, body["count"]
  end

  test "a setting says how many searches a visitor may make" do
    Rails.cache.clear
    Htmseek::Settings.set("core", "visitor_searches", "1", by: "me@example.org")
    asked = Array.new(2) { post at("/api/search"), params: { q: "" }, as: :json; response.status }

    assert_equal [ 400, 429 ], asked
  end

  test "a setting says how many results a search shows" do
    Htmseek::Settings.set("core", "search_results", "12", by: "me@example.org")

    assert_equal [ 12, 5 ], [ {}, { "limit" => 5 } ].map { Htmseek::Search::Request.from({ "q" => "ferns", **it }).limit }
  end
end
