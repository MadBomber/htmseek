require "test_helper"

# A result is a document: a long one, whose text is in many memories, is one
# everywhere, and a document that two collections have is in each its own.
class OneDocumentTest < ActionDispatch::IntegrationTest
  TITLE = "Shade in the garden"
  LONG  = Array.new(300) { "Paragraph #{it} is about ferns that like shade." }.join("\n\n").freeze

  setup { Htmseek::Shelf.reset! }
  teardown { Htmseek::Dataset.shelves.clear }

  def body = JSON.parse(response.body)
  def ask(path, collection) = get(at("/api/#{path}", collection)) && body

  # @return [Hash{String => Integer}] what each bar of a chart counts
  def bars(charts, of) = charts["groups"].find { it["of"] == of }["values"].to_h { it.values_at("text", "count") }

  # A book from a shelf of the collection
  def shelve(collection, text: LONG, key: "ferns", title: TITLE)
    source = Source.first(collection_id: collection.id) || Source.create(collection_id: collection.id, kind: "shelf", name: "Shelf of #{collection.name}", where: "main", every_hours: 24)
    given  = { kind: "shelf", title:, facets: { "room" => "hall", "year" => 1998, "keywords" => %w[shade ferns] }, details: { "people" => [ { "name" => "Ann Lee" } ] }, date: Date.new(2025, 1, 2) }
    remember_document(key, collection:, source:, text:, **given)
  end

  # @return [Array<Hash>] the results of a search in the collection
  def found(collection) = ask("results?q=ferns", collection)["hits"]

  test "a document in many memories is one result everywhere" do
    garden = make_collection("Garden", domain: "garden")
    book   = shelve(garden)
    assert_operator book.node_ids.size, :>, 3

    assert_equal [ [ book.id, TITLE ] ], found(garden).map { it.values_at("id", "title") }
    assert_equal [ book.id ], ask("drawing", garden)["documents"].pluck("id")
    charts = ask("charts", garden)
    assert_equal [ 1, [ [ 2025, 1 ] ] ], [ charts["total"], charts["years"]["now"] ]
    assert_equal({ "hall" => 1 }, bars(charts, "facet.room"))
    assert_equal({ "ferns" => 1, "shade" => 1 }, bars(charts, "facet.keywords"))
  end

  test "a search shows a document once, with the best of its passages" do
    garden = make_collection("Garden", domain: "garden")
    book   = shelve(garden)
    one    = found(garden).sole

    assert_equal [ book.id, TITLE, book.node_ids.size ], one.values_at("id", "title", "pieces")
    assert_includes 1..book.node_ids.size, one["piece"]
    assert_match(/ferns that like shade/, one["passage"].map(&:first).join)
  end

  test "the drawer has the whole text of a document in many memories" do
    garden = make_collection("Garden", domain: "garden")
    book   = shelve(garden)
    shown  = ask("articles/#{book.id}", garden)

    assert_equal [ book.node_ids.size, LONG, "hall" ], [ shown["pieces"], shown["text"].map(&:first).join, shown["venue"] ]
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

    assert_equal 1, ask("drawing", garden)["total"], "they are found as one"
    assert_equal 1, ask("drawing", garden)["documents"].size
    # HTM counts by the document that a memory names, so the charts have them as one, as the results do
    assert_equal({ "hall" => 1 }, bars(ask("charts", garden), "facet.room"))
    [ one, two ].each { ask("articles/#{it.id}", garden) && assert_response(:success) }
  end

  test "of a document that two collections have, neither shows the other's" do
    garden, general = %w[garden general].map { make_collection("#{it.capitalize} one", domain: it) }
    books = [ garden, general ].to_h { [ it, shelve(it) ] }
    assert_empty books[garden].node_ids & books[general].node_ids

    { garden => general, general => garden }.each do |here, there|
      own, other = books.values_at(here, there)
      assert_equal [ own.id ], found(here).pluck("id")
      assert_equal [ own.id ], ask("drawing", here)["documents"].pluck("id")
      assert_equal({ "hall" => 1 }, bars(ask("charts", here), "facet.room"))
      ask("articles/#{own.id}", here) && assert_response(:success)
      ask("articles/#{other.id}", here) && assert_response(:not_found)
      ask("articles/#{own.node_id}", here) && assert_response(:not_found)
      taken = JSON.parse(get(at("/export/graph.html", here)) && response.body[%r{<script[^>]*type="application/json"[^>]*>(.*?)</script>}m, 1])
      assert_equal [ own.id ], taken["documents"].pluck("id")
      assert_equal [ own.id.to_s ], taken["details"].keys
    end
  end

  test "a search finds what is in the collection it is asked in, and nothing of another" do
    garden, general = %w[garden general].map { make_collection("#{it.capitalize} one", domain: it) }
    fern  = shelve(garden, text: "Ferns like shade.")
    other = shelve(general, text: "Ferns like shade, and so do hostas.")

    { garden => fern, general => other }.each do |here, own|
      assert_equal [ own.id ], found(here).pluck("id")
    end
  end

  # Both documents mean the same, and exactly what is asked: a search that looked beyond its
  # collection would find the other one first as often as its own
  test "a search by meaning finds what is in the collection it is asked in, and nothing of another" do
    garden, general = %w[garden general].map { make_collection("#{it.capitalize} one", domain: it) }
    fern  = shelve(garden, text: "Ferns like shade.")
    other = shelve(general, text: "Ferns like shade, and so do hostas.")
    HTM.db[:nodes].where(id: fern.node_ids + other.node_ids).update(embedding: "{1:1.0}/2000")

    { garden => fern, general => other }.each do |here, own|
      close, taken_in = [ "close?q=moss", "results?q=moss&m=1" ].map { |path| meaning("moss") { ask(path, here) } }

      assert_equal [ [ own.id ], nil ], [ close["hits"].pluck("id"), close["trouble"] ]
      assert_equal [ [ own.id ], 1, true ], [ taken_in["hits"].pluck("id"), taken_in["total"], taken_in["meaning"]["asked"] ]
      assert_empty ask("results?q=moss", here)["hits"], "the words alone find neither"
    end
  end

  private
    # A model that reads the question as what both documents mean
    def meaning(question)
      before = HTM.config.embedding_generator
      HTM.config.embedding_generator = ->(text) { text.include?(question) ? [ 1.0, *Array.new(1999, 0.0) ] : flunk("It was asked “#{text}”.") }
      yield
    ensure
      HTM.config.embedding_generator = before
      HTM::EmbeddingService.reset_circuit_breaker!
    end
end
