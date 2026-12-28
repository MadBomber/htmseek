require "test_helper"
require_relative "../support/fake_models"

# A result is a document: a long one, whose text is in many memories, is one
# everywhere, and a document that two collections have is in each its own.
class OneDocumentTest < ActionDispatch::IntegrationTest
  TITLE = "Shade in the garden"
  LONG  = Array.new(300) { "Paragraph #{it} is about ferns that like shade." }.join("\n\n").freeze
  Hits  = Data.define(:rows) { def recall(*, **) = rows }

  setup { Htmseek::Shelf.reset! }
  teardown { Htmseek::Dataset.shelves.clear }

  def body = JSON.parse(response.body)
  def ask(path, collection) = get(at("/api/#{path}", collection)) && body

  # A book from a shelf of the collection
  def shelve(collection, text: LONG, key: "ferns", title: TITLE)
    source = Source.first(collection_id: collection.id) || Source.create(collection_id: collection.id, kind: "shelf", name: "Shelf of #{collection.name}", where: "main", every_hours: 24)
    given  = { kind: "shelf", title:, facets: { "room" => "hall", "year" => 1998, "keywords" => %w[shade ferns] }, details: { "people" => [ { "name" => "Ann Lee" } ] }, date: Date.new(2025, 1, 2) }
    remember_document(key, collection:, source:, text:, **given)
  end

  # What HTM finds is not asked for here: every memory of the collection, as it gives them
  def found(collection, **request)
    rows = HTM.db[:nodes].where(namespace: collection.namespace, deleted_at: nil).order(:id).select(:id, :content).map { it.transform_keys(&:to_s) }
    collection.within { Htmseek::Search.new({ "q" => "ferns", **request.transform_keys(&:to_s) }, Htmseek::Dataset.for(collection.refresh), memory: Hits.new(rows)).present(rows) }
  end

  test "a document in many memories is one result everywhere" do
    garden = make_collection("Garden", domain: "garden")
    book   = shelve(garden)
    assert_operator book.node_ids.size, :>, 3

    assert_equal [ [ book.id, TITLE ] ], ask("names", garden).select { it["kind"] == "article" }.map { it.values_at("id", "name") }
    graph = ask("graph", garden)
    assert_equal 1, graph["kinds"].to_h["article"]
    assert_nil graph["kinds"].to_h["proposition"]
    charts = ask("observatory/charts", garden)
    assert_equal [ 1, [ book.id ] ], [ charts["slice"]["articles"], charts["time"]["years"].sole["articles"] ]
    assert_equal [ { "value" => "hall", "articles" => [ book.id ] } ], ask("observatory/facets/room", garden)["rows"]
    assert_equal %w[ferns shade], ask("observatory/facets/keywords", garden)["rows"].map { it["value"] }.sort
  end

  test "a search shows a document once, with the best of its passages" do
    garden = make_collection("Garden", domain: "garden")
    book   = shelve(garden)
    one    = found(garden).sole

    assert_equal [ "article", book.id, TITLE ], one.values_at(:kind, :id, :text)
    assert one[:passage].start_with?("Paragraph 0 is about ferns"), one[:passage]
    assert_operator one[:passage].size, :<=, Htmseek::Search::Row::PASSAGE
  end

  test "the drawer has the whole text of a document in many memories" do
    garden = make_collection("Garden", domain: "garden")
    book   = shelve(garden)
    shown  = ask("articles/#{book.id}", garden)

    assert_equal [ book.node_ids.size, LONG, "hall" ], [ shown["pieces"], shown["abstract"].map(&:first).join, shown["venue"] ]
    assert_equal({ "room" => %w[hall], "year" => %w[1998], "keywords" => %w[shade ferns] }, shown["facets"].to_h { |facet| [ facet["key"], facet["values"].map { it["text"] } ] }.slice("room", "year", "keywords"))
    assert_empty shown["similar"]
  end

  test "what goes beside every memory of a document can be counted by HTM" do
    book = shelve(make_collection("Garden", domain: "garden"))
    said = HTM.db[:nodes].where(id: book.node_ids).order(:id).select_map(:metadata).map(&:to_h)

    assert_equal [ [ book.id, "shelf", book.source_ids ] ], said.map { it.values_at("document_id", "kind", "source_ids") }.uniq
    assert_equal (0...said.size).to_a, said.map { it["piece"] }.sort
    assert_equal [ [ "hall", 1998, %w[shade ferns] ] ], said.map { it.values_at("room", "year", "keywords") }.uniq
    assert(said.none? { it.key?("source") || it.key?("title") })
  end

  test "two documents with one text are two, though they have one memory" do
    garden   = make_collection("Garden", domain: "garden")
    one, two = %w[a b].map { shelve(garden, key: it, text: "Ferns like shade.") }
    assert_equal one.node_ids, two.node_ids

    assert_equal [ one.id, two.id ], found(garden).map { it[:id] }.sort
    assert_equal 2, ask("graph", garden)["kinds"].to_h["article"]
    assert_equal [ one.id, two.id ], ask("observatory/facets/room", garden)["rows"].sole["articles"].sort
    [ one, two ].each { ask("articles/#{it.id}", garden) && assert_response(:success) }
  end

  test "of a document that two collections have, neither shows the other's" do
    garden, general = %w[garden general].map { make_collection("#{it.capitalize} one", domain: it) }
    books = [ garden, general ].to_h { [ it, shelve(it) ] }
    assert_empty books[garden].node_ids & books[general].node_ids

    { garden => general, general => garden }.each do |here, there|
      own, other = books.values_at(here, there)
      assert_equal [ own.id ], ask("names", here).select { it["kind"] == "article" }.map { it["id"] }
      assert_equal [ own.id ], found(here).map { it[:id] }
      assert_equal [ own.id ], ask("graph", here)["ids"].zip(ask("graph", here)["labels"]).select { |_id, label| label == TITLE }.map(&:first)
      assert_equal [ own.id ], ask("observatory/facets/room", here)["rows"].sole["articles"]
      assert_equal 1, ask("x/authors/count?q=Lee", here)["articles"]
      assert_equal [ own.id ], ask("x/authors?q=Lee", here)["shown"]["articles"].map { it["id"] }
      ask("articles/#{own.id}", here) && assert_response(:success)
      ask("articles/#{other.id}", here) && assert_response(:not_found)
      ask("articles/#{own.node_id}", here) && assert_response(:not_found)
      points = JSON.parse(get(at("/export/graph.html", here)) && response.body[%r{<script[^>]*type="application/json"[^>]*>(.*?)</script>}m, 1])["points"]
      assert_equal [ own.id ], points.select { it["kind"] == "article" }.map { it["id"] }
    end
  end

  test "a search finds what is in the collection it is asked in, and nothing of another" do
    garden, general = %w[garden general].map { make_collection("#{it.capitalize} one", domain: it) }
    fern  = shelve(garden, text: "Ferns like shade.")
    other = shelve(general, text: "Ferns like shade, and so do hostas.")

    { garden => fern, general => other }.each do |here, own|
      FakeModels.new(MemoryFixture.new).during { post at("/api/search", here), params: { q: "ferns shade" }, as: :json }
      columns = response.body.scan(/^event: column\ndata: (.*)$/).map { JSON.parse(it.first) }
      assert_empty columns.filter_map { it["error"] }
      columns = columns.to_h { |column| [ column["strategy"], column["found"].map { it["id"] } ] }
      assert_equal [ own.id ], columns["fulltext"]
      assert_empty columns.values.flatten - [ own.id ]
    end
  end

  test "a facet that no source here has is not counted" do
    ask("observatory/facets/room", make_collection("Bare"))
    assert_response :not_found
  end
end
