require "test_helper"
require_relative "../../support/accepts_a_query"

class DrawingsControllerTest < ActionDispatch::IntegrationTest
  include AcceptsAQuery
  accepts_a_query "/api/drawing"

  test "the documents, and what two or more of them have" do
    answer = ask_with("f=facet.room.hall")

    assert_equal [ 5, false, 60, 0 ], answer.values_at("total", "too_many", "limit", "left_out")
    assert_equal ids(:ferns, :hostas, :mosses, :lilies, :roses).sort, answer["documents"].pluck("id").sort
    assert_equal [ "Ferns", "1998-04-01" ], answer["documents"].find { it["id"] == ids(:ferns).first }.values_at("title", "date")
    slug = thing(answer, "name.pest.slug")
    assert_equal [ "name", "pest", "Pests", "slug", ids(:ferns, :hostas).sort ], [ *slug.values_at("kind", "group", "label", "text"), slug["documents"].sort ]
    assert_equal [ "term", "Beds", "tag", 2 ], thing(answer, "term..beds:north").then { [ *it.values_at("kind", "label", "token"), it["documents"].size ] }
    assert_equal ids(:ferns, :hostas, :roses).sort, thing(answer, "facet.authors.Ann")["documents"].sort, "a list without narrow"
    assert_equal ids(:ferns, :hostas).sort, thing(answer, "facet.keywords.shade")["documents"].sort
    assert_empty answer["shared"].select { it["documents"].size < 2 || it["documents"].uniq != it["documents"] }
    assert_nil thing(answer, "facet.room.hall"), "what is chosen joins nothing"
  end

  test "the sources are named" do
    listed = thing(ask_with("q=shade"), "facet.source.#{@main.id}")

    assert_equal [ "Source", @main.name ], listed.values_at("label", "text")
  end

  test "what all have is left out unless the documents are few" do
    assert_nil thing(ask_with("f=only..#{ids(:ferns, :hostas, :mosses, :ivies).join("-")}"), "facet.source.#{@main.id}")
    assert thing(ask_with("f=only..#{ids(:ferns, :hostas).join("-")}"), "name.pest.slug")
  end

  # Beside those of the contract: a term below one that is also filed, and words and names in other pieces of long books
  OTHERS = [ "f=term..beds%3Anorth%3Aeast", "q=orchid", "q=orchid&f=facet.room.hall", "f=name.plant.fern", "q=shade&f=name.plant.fern" ].freeze

  test "what a shared thing joins is what choosing it leaves" do
    file_under_two_beds
    shelve_two_long
    [ *AcceptsAQuery::QUERIES, *OTHERS ].map { numbered(it) }.each { |query| assert_every_click_gives_its_number(query) }
  end

  test "a term above the chosen one counts what is filed directly and below" do
    file_under_two_beds

    assert_nil thing(ask_with("f=term..beds%3Anorth%3Aeast"), "term..beds:north"), "all four have it"
  end

  test "a name of a long book counts when one piece has the words too" do
    long = shelve_two_long
    fern = thing(ask_with("q=shade"), "name.plant.fern")

    assert_equal long.map(&:id), long.map(&:id) & fern["documents"]
    assert_nil thing(ask_with("q=orchid"), "name.plant.fern")
    assert_nil thing(ask_with("f=name.plant.fern"), "name.plant.moss")
  end

  test "a facet that finds its documents itself is counted and merged by what it finds" do
    spellings = { "Ann" => %w[Ann Cy], "Cy" => %w[Ann Cy], "Bo" => %w[Bo] }
    finder = ->(collection, value, limit) do
      names = spellings.fetch(value)
      Document.where(collection_id: collection.id).all.select { it.facets.to_h["people"].to_a.intersect?(names) }.map(&:id).first(limit)
    end

    with_finder(finder) do
      answer = ask_with("q=shade")
      answer["shared"].select { it["group"] == "authors" }.each do |one|
        assert_equal ask_with("q=shade&#{URI.encode_www_form(f: one["filter"])}")["total"], one["documents"].size, one["filter"]
      end
    end
  end

  test "a term has what is filed below it" do
    north = thing(ask_with(""), "term..beds:north")

    assert_includes north["documents"], ids(:ivies).first, "filed under the east corner, which is below"
  end

  test "above the limit there are no documents, but filters that bring it under" do
    Htmseek::Settings.set("core", "graph_limit", 10, by: "me@example.org")
    answer = ask_with("")

    assert_equal [ 12, true, 10 ], answer.values_at("total", "too_many", "limit")
    assert_nil answer["documents"]
    assert_not_empty answer["suggestions"]
    answer["suggestions"].each do |one|
      assert_operator one["count"], :<=, 10
      assert_equal one["count"], ask_with(URI.encode_www_form(f: one["filter"]))["total"], one["filter"]
    end
  end

  test "at the limit it is drawn" do
    Htmseek::Settings.set("core", "graph_limit", 12, by: "me@example.org")

    assert_equal 12, ask_with("")["documents"].size
  end

  test "one above the limit there is no picture" do
    Htmseek::Settings.set("core", "graph_limit", 11, by: "me@example.org")
    answer = ask_with("")

    assert_equal [ 12, true, 11, nil ], answer.values_at("total", "too_many", "limit", "documents")
  end

  test "names beyond those that are listed lead under the limit" do
    Htmseek::Settings.set("core", "column_values", 3, by: "me@example.org")
    fill_crowd("fern" => 15, "moss" => 15, "ivy" => 15, "yarrow" => 5)
    answer = ask_with("")

    assert_equal [ [ "name.plant.yarrow", 5 ] ], answer["suggestions"].map { it.values_at("filter", "count") }
  end

  test "when nothing leads under the limit, what narrows well is offered with its number" do
    fill_crowd("fern" => 15)
    answer = ask_with("")

    assert_equal [ [ "name.plant.fern", 15 ] ], answer["suggestions"].map { it.values_at("filter", "count") }
    assert_equal 15, ask_with("f=name.plant.fern")["total"]
  end

  test "the number of queries does not grow with what is drawn" do
    queries_of("q=lawn") # what is looked up once for all requests
    few, many = queries_of("f=facet.room.cellar"), queries_of("q=shade")
    shelve_two_long

    assert_equal few, many
    assert_equal many, queries_of("q=shade&y=1000-3000")
  end

  test "of two with the same text one is drawn" do
    Htmseek::Shelf.items["twin"] = Htmseek::Shelf.items["ferns"].merge(isbn: "isbn-twin")
    read(@main)
    ferns, twin = Document.where(collection_id: @shelf.id, title: "Ferns").order(:id).all
    assert_equal ferns.node_ids, twin.node_ids, "one memory"
    answer = ask_with("f=facet.room.hall")
    drawn = answer["documents"].pluck("id")

    assert_equal [ 5, 5 ], [ drawn.size, drawn.uniq.size ]
    assert_empty answer["shared"].flat_map { it["documents"] } - drawn
    assert_empty answer["shared"].reject { it["documents"] == it["documents"].uniq }
  end

  test "a long document is one, with what all its pieces name" do
    long = shelve_long
    answer = ask_with("f=facet.room.hall")

    assert_equal 1, answer["documents"].pluck("id").count(long.id)
    assert_includes thing(answer, "name.plant.fern")["documents"], long.id
  end

  private
    def thing(answer, filter) = answer["shared"]&.find { it["filter"] == filter }

    def assert_every_click_gives_its_number(query)
      ask_with(query)["shared"].to_a.each do |one|
        chosen = [ query, URI.encode_www_form(f: one["filter"]) ].reject(&:empty?).join("&")
        assert_equal one["documents"].size, ask_with(chosen)["total"], "#{query}: #{one["filter"]}"
      end
    end

    # With ivies and mint, four in the east corner; two of them filed under the north bed itself as well
    def file_under_two_beds
      %w[figs dates].each do |key|
        terms = %w[N E].map { Htmseek::Term.new(vocabulary: "beds", code: it, name: Narrowing::BEDS[it].first) }
        Htmseek::Shelf.items[key] = { title: key.capitalize, text: "#{key.capitalize} ripen by the east wall.", room: "hall", terms:, isbn: "isbn-#{key}" }
      end
      read(@main)
      north = HTM.db[:tags].where(name: "beds:north", namespace: @shelf.namespace).get(:id)
      %w[figs dates].each { |key| HTM.db[:node_tags].insert(node_id: book(key, @main).node_ids.first, tag_id: north) }
    end

    # Two books of several pieces: "shade" is in all, "orchid" in the last, "fern" is named in the third and "moss" in the fifth
    #
    # @return [Array<Document>]
    def shelve_two_long
      %w[almanac annual].map do |key|
        parts = (1..12).map { |part| "## Part #{part}\n\n#{Array.new(60) { "Line #{part}.#{it} of the #{key} says that shade is worth having." }.join(" ")}" }
        Htmseek::Shelf.items[key] = { title: key.capitalize, text: [ *parts, "## Last\n\nThe orchid blooms in the #{key}." ].join("\n\n"), room: "hall" }
        read(@main)
        book(key, @main).tap do |long|
          mention(long.node_ids[2], "fern" => "plant")
          mention(long.node_ids[4], "moss" => "plant")
        end
      end
    end

    # Thirty books that are alike but for what they name, in place of the shelf, with the fewest that can be drawn
    #
    # @param names [Hash{String => Integer}] a plant => how many of the books name it
    def fill_crowd(names)
      Htmseek::Settings.set("core", "graph_limit", 10, by: "me@example.org")
      @shelf = make_collection("Crowd", domain: "garden")
      source = attach_shelf(collection: @shelf, where: "crowd", limit: 50)
      30.times { |number| Htmseek::Shelf.items("crowd")["crowd-#{number}"] = { title: "Crowd #{number}", text: "Bed #{number} is one of many.", room: "hall" } }
      read(source)
      books = Document.where(collection_id: @shelf.id).order(:id).all
      names.each { |name, held| books.last(held).each { mention(it.node_ids.first, name => "plant") } }
      @shelf.refresh
    end

    # "people" as a list of who is on each book, found by the block
    def with_finder(finder, &)
      registry = Htmseek.registry
      all = registry.method(:facets_for)
      replaced = ->(**asked) { all.call(**asked).map { it.key == "authors" ? it.with(ids: finder) : it } }
      registry.stub(:facets_for, replaced, &)
    end

    # @return [Integer] statements that one answer takes of the database
    def queries_of(query)
      Htmseek::ResultSet::Asking.reset!
      seen = []
      logger = Object.new
      %i[info debug warn error].each { |level| logger.define_singleton_method(level) { |line| seen << line } }
      HTM.db.loggers << logger
      ask_with(query)
      File.write("/private/tmp/claude-501/s/288313192956/scratchpad/q-#{query.sum}.log", seen.map { it.sub(/\A\([\d.]+s\) /, "").tr("\n", " ")[0, 100] }.join("\n")) if ENV["SHOW"]
      seen.size
    ensure
      HTM.db.loggers.delete(logger)
    end
end
