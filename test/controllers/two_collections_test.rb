require "test_helper"

# Two collections side by side: neither sees anything of the other, and a
# visitor cannot tell a private one from one that does not exist
class TwoCollectionsTest < ActionDispatch::IntegrationTest
  setup do
    @ferns = make_collection("Ferns")
    @seas  = make_collection("Seas", public: false)
    @fern  = remember_document("1", collection: @ferns, source: make_source("f", collection: @ferns), title: "Fern shade", text: "Ferns like shade.")
    @sea   = remember_document("1", collection: @seas, source: make_source("s", collection: @seas), title: "Sea salt", text: "Seas are salty.")
    @source = nil
  end

  teardown { [ Htmseek::Dataset.shelves, Htmseek::Crew.offices, Htmseek::Caretakers.offices ].each(&:clear) }

  def body = JSON.parse(response.body)

  # Every address of a collection that is asked with GET
  PAGES = %w[ /export/graph.html /sources /api/graph /api/names /api/status /api/overview /api/observatory/charts /api/knowledge/meta /api/search/choices
              /api/results?q=sea /api/close?q=sea /api/values?of=facet.source /api/x/authors/people?find=x /api/memory/health /api/memory/notes /api/x/shelf/items /api/nothing ].unshift("").freeze

  test "to a visitor a private collection is as one that does not exist, wherever he asks" do
    as_in_production = Rails.application.env_config.merge("action_dispatch.show_detailed_exceptions" => false)
    Rails.application.stub(:env_config, as_in_production) do
      PAGES.each do |path|
        private_one, missing = %w[seas nowhere].map do |slug|
          get "/c/#{slug}#{path}"
          [ response.status, response.media_type, response.body.gsub(slug, "") ]
        end
        assert_equal 404, private_one.first, path
        assert_equal missing, private_one, path
      end
    end
  end

  test "to a visitor the lists leave the private one out" do
    get collections_path
    assert_includes response.body, "Ferns"
    assert_not_includes response.body, "Seas"
    get collection_path(@ferns)
    assert_response :success
    assert_not_includes response.body, "Seas"
  end

  test "who is signed in opens both, and each has its own" do
    sign_in
    { @ferns => [ @fern, @sea ], @seas => [ @sea, @fern ] }.each do |collection, (own, other)|
      get at("/api/graph", collection)
      assert_equal [ own.title, "Catalogue Reader" ], body["labels"]
      get at("/api/articles/#{own.id}", collection)
      assert_response :success
      get at("/api/articles/#{other.id}", collection)
      assert_response :not_found
      get at("/export/graph.html", collection)
      assert_not_includes response.body, other.title
      get collection_sources_path(collection)
      assert_not_includes response.body, other.title
    end
  end

  test "health and notes are those of the collection" do
    sign_in
    note = HTM.db[:nodes].insert(namespace: @seas.answers_namespace, content: "A note", content_hash: "n" * 64, epistemic_status: "inferred")
    get at("/api/memory/health", @ferns)
    assert_equal [ @ferns.namespace ], body["namespaces"].map { it["name"] }
    get at("/api/memory/notes", @ferns)
    assert_not_includes response.body, "A note"
    post at("/api/memory/notes/#{note}/forget", @ferns)
    assert_response :unprocessable_content
    get at("/api/memory/notes", @seas)
    assert_equal [ [ "A note", false ] ], body["notes"].map { it.values_at("text", "forgotten") }
  end

  test "robots, links and mentions of another collection are not in the graph" do
    robot  = HTM.db[:robots].insert(name: "Sea reader")
    entity = HTM.db[:entities].insert(namespace: @seas.namespace, name: "salt", entity_type: "thing")
    HTM.db[:robot_nodes].insert(robot_id: robot, node_id: @sea.node_id)
    HTM.db[:node_entities].insert(node_id: @sea.node_id, entity_id: entity, surface_text: "salt")
    HTM.db[:entity_aliases].insert(entity_id: entity, alias: "brine")
    ferns, seas = [ @ferns, @seas ].map { Htmseek::Graph.rows(HTM.db, namespace: it.namespace) }
    assert_not_includes ferns[:robots].map { it[:id] }, robot
    assert_empty ferns.values_at(:mentions, :aliases, :entities, :links).flatten
    assert_equal [ true, [ entity ], %w[brine] ], [ seas[:robots].any? { it[:id] == robot }, seas[:mentions].map { it[:entity_id] }, seas[:aliases].map { it[:alias] } ]
  end

  test "a question of another collection is not told, and the pages of the crew are apart" do
    offices = [ @ferns, @seas ].map { Htmseek::Crew.for(it) }
    assert_equal 2, offices.map { it.pages.instance_variable_get(:@folder) }.uniq.size
    assert_equal 2, offices.map(&:crew).uniq.size
    assert_equal [ @ferns, @seas ].map(&:namespace), [ @ferns, @seas ].map { Htmseek::Caretakers.for(it).queue.instance_variable_get(:@namespace) }
  end

  test "what threads do below a request is done in its collection" do
    @seas.within { assert_equal @seas.namespace, Thread.new { HTM::Namespace.home }.value }
    assert_equal Htmseek::NOWHERE, HTM::Namespace.home
  end

  test "a plugin's controller is given the collection, and needs a login unless it says otherwise" do
    get at("/api/x/shelf/items", @ferns)
    assert_equal({ "collection" => "ferns", "namespace" => @ferns.namespace, "memories" => 1 }, body)
    post at("/api/x/shelf/items", @ferns)
    assert_response :unauthorized
  end

  test "a plugin's controller answers who is signed in, for the private one too" do
    sign_in
    post at("/api/x/shelf/items", @seas)
    assert_response :success
  end
end
