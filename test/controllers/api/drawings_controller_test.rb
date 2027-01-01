require "test_helper"
require_relative "../../support/accepts_a_query"

class DrawingsControllerTest < ActionDispatch::IntegrationTest
  include AcceptsAQuery
  accepts_a_query "/api/drawing"

  test "the documents, and what two or more of them have" do
    answer = ask_with("f=facet.room.hall")

    assert_equal [ 5, 60, 500, 28, 0, [] ], answer.values_at("total", "limit", "most", "shared_limit", "left_out", "suggestions")
    assert_equal({ "documents" => [], "shared" => [] }, answer["choices"], "all of it is drawn")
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

  test "what one document leads to is in the picture when both are, with its kind and its direction" do
    lead(:lilies, mosses: "embed", thyme: "link", roses: nil)
    lead(:mosses, lilies: "link")
    lilies, mosses, roses = ids(:lilies, :mosses, :roses)
    answer = ask_with("f=facet.room.hall")

    assert_equal [ [ lilies, mosses, "embed" ], [ lilies, roses, nil ], [ mosses, lilies, "link" ] ].to_set, answer["links"].to_set { it.values_at("from", "to", "kind") }
    assert_equal 0, answer["links_left_out"]
    assert_empty ask_with("f=facet.room.attic")["links"], "thyme is there, what leads to it is not"
  end

  test "of more links than are drawn the first are, and the page is told how many are not" do
    lead(:lilies, mosses: "embed", roses: nil, ferns: "link")
    drawing = Htmseek::Drawing.new(Htmseek::ResultSet.new(Htmseek::Query.new, @shelf))
    drawn   = drawing.send(:links, ids(*BOOKS.keys), most: 2)

    assert_equal [ 2, 1 ], [ drawn[:links].size, drawn[:links_left_out] ]
    Link.stub(:count_among, ->(*) { flunk "They are counted though all are drawn." }) do
      assert_equal [ 3, 0 ], drawing.send(:links, ids(*BOOKS.keys), most: 4).then { [ it[:links].size, it[:links_left_out] ] }
    end
  end

  # What "Show in graph" asks for (public/js/drawer/parts.js)
  test "a document alone is drawn, and as many as the page may ask for" do
    fern = ids(:ferns).first
    assert_equal [ fern ], ask_with("f=only..#{fern}")["documents"].pluck("id")

    Htmseek::Settings.set("core", "graph_limit", 10, by: "me@example.org")
    get "/c/#{@shelf.slug}"
    most = JSON.parse(css_select("script#htmseek").first.text)["graph_limit"]
    first = ids(*BOOKS.keys).first(most)
    answer = ask_with("f=only..#{first.join("-")}")

    assert_equal [ 10, first.sort, [] ], [ most, answer["documents"].pluck("id").sort, answer["suggestions"] ]
  end

  test "the sources are named" do
    listed = thing(ask_with("q=shade"), "facet.source.#{@main.id}")

    assert_equal [ "Source", @main.name ], listed.values_at("label", "text")
  end

  test "what all have is left out unless the documents are few" do
    assert_nil thing(ask_with("f=only..#{ids(:ferns, :hostas, :mosses, :ivies).join("-")}"), "facet.source.#{@main.id}")
    assert thing(ask_with("f=only..#{ids(:ferns, :hostas).join("-")}"), "name.pest.slug")
  end

  # Statements of the database for one drawing, without those of a plugin's finder. One of them asks for the kinds of
  # the collection's sources: only where one has tags of its own are they kept from the models (Htmseek::FreeTags). One reads
  # the links between the documents that are drawn
  QUERIES = 15

  # Beside those of the contract: a term below one that is also filed, words and names in other pieces of long
  # books, documents like one, two names, and search by meaning
  OTHERS = [ "f=term..beds%3Anorth%3Aeast", "q=orchid", "q=orchid&f=facet.room.hall", "f=name.plant.fern", "q=shade&f=name.plant.fern",
             "f=like..FERNS", "f=name.plant.fern&f=name.pest.slug", "q=shade&m=1", "q=orchid&m=1" ].freeze

  test "what a shared thing joins is what choosing it leaves" do
    file_under_two_beds
    shelve_two_long
    [ *AcceptsAQuery::QUERIES, *OTHERS ].map { numbered(it) }.each { |query| assert_every_click_gives_its_number(query) }
  end

  test "when the model stops answering, the drawing is that of the words" do
    words = ask_with("q=shade")
    (1..3).each do |answers|
      meant = with_a_model_that_answers(answers) { get("/c/#{@shelf.slug}/api/drawing?q=shade&m=1") && response }

      assert_equal 200, meant.status, "after #{answers} answers"
      answer = JSON.parse(meant.body)
      assert_equal answer["total"], answer["documents"].size, "after #{answers} answers"
      assert_equal words["shared"], answer["shared"], "after #{answers} answers" if answer["total"] == words["total"]
    end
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

  # Ann is also written Cy, as the finder has it: on the books with "shade" they are never together
  SPELLINGS = { "Ann" => %w[Ann Cy], "Cy" => %w[Ann Cy], "Bo" => %w[Bo] }.freeze

  test "a facet that finds its documents itself is counted and merged by what it finds" do
    calls = []

    with_finder(spelled_finder(calls)) do
      authors = ask_with("q=shade")["shared"].select { it["group"] == "authors" }

      assert_equal [ [ "Bo", "facet.authors.Bo", ids(:ferns, :mosses, :ivies, :mint).sort ], [ "Ann", "facet.authors.Ann", ids(:ferns, :hostas, :mint).sort ] ],
                   authors.map { [ it["text"], it["filter"], it["documents"].sort ] }
      assert_equal %w[Ann Bo Cy], calls.sort, "once for each value"
      authors.each { |one| assert_equal one["documents"].size, ask_with("q=shade&#{URI.encode_www_form(f: one["filter"])}")["total"], one["filter"] }
      assert_nil thing(ask_with("q=shade&f=facet.authors.Cy"), "facet.authors.Ann"), "chosen under another spelling"
    end
  end

  test "a value that finds more than a search lists is not offered" do
    many = ->(_, value, limit) { value == "Bo" ? [ *ids(:ferns, :mosses), *(1..Htmseek::ResultSet::KEPT).map { -it } ].first(limit) : spelled_finder([]).call(@shelf, value, limit) }

    with_finder(many) { assert_equal %w[Ann], ask_with("q=shade")["shared"].select { it["group"] == "authors" }.pluck("text") }
  end

  test "what there are no calls for is counted with what is not drawn" do
    with_finder(spelled_finder([])) do
      stub_const(Htmseek::Drawing::Finders, :CALLS, 1) do
        answer = ask_with("q=shade")

        assert_equal %w[Bo], answer["shared"].select { it["group"] == "authors" }.pluck("text")
        assert_equal 1, answer["left_out"], "Ann is on two of them; nobody is asked whether Cy is on more than one"
      end
    end
  end

  test "a suggestion does not widen what is chosen" do
    Htmseek::Settings.set("core", "graph_limit", 10, by: "me@example.org")
    fill_crowd({ "fern" => 6 }, rooms: { "hall" => 20, "attic" => 10 })
    answer = ask_with("f=facet.room.hall")

    assert_equal [ [ "name.plant.fern", 6 ] ], answer["suggestions"].map { it.values_at("filter", "count") }
  end

  test "a filter that leaves just the limit is offered" do
    Htmseek::Settings.set("core", "column_values", 3, by: "me@example.org")
    fill_crowd({ "fern" => 10, "moss" => 15 })

    assert_equal [ [ "name.plant.fern", 10 ] ], ask_with("")["suggestions"].map { it.values_at("filter", "count") }
  end

  test "of more than are drawn the first are, in the order of the results" do
    Htmseek::Settings.set("core", "graph_limit", 11, by: "me@example.org")
    answer = ask_with("s=oldest")
    listed = Htmseek::ResultSet.new(Htmseek::Query.read("s=oldest"), @shelf).ids

    assert_equal [ 12, 11, "oldest", [ 11, 12 ] ], [ *answer.values_at("total", "limit", "sort"), answer["choices"]["documents"] ]
    assert_equal listed.first(11), answer["documents"].pluck("id")
    assert_empty answer["shared"].flat_map { it["documents"] } - listed.first(11), "what is shared is counted in what is drawn"
  end

  test "the reader chooses how many are drawn, up to the most that the setting allows" do
    assert_equal [ 3, 3 ], sized("documents=3").then { [ it["limit"], it["documents"].size ] }
    assert_equal [ 500, 12 ], sized("documents=all").then { [ it["limit"], it["documents"].size ] }
    Htmseek::Settings.set("core", "graph_most", 10, by: "me@example.org")

    %w[documents=all documents=11 shared=60].each { |asked| assert_equal [ 10, 10 ], sized(asked).then { [ it["limit"], it["documents"].size ] }, asked }
  end

  test "the reader chooses how many shared things are drawn" do
    all = sized("")
    few = sized("shared=2")

    assert_equal all["shared"].first(2), few["shared"]
    assert_equal all["shared"].size + all["left_out"], 2 + few["left_out"]
    assert_equal 120, sized("shared=9999")["shared_limit"]
  end

  test "a size that is none is refused" do
    [ "documents=0", "documents=many", "documents=", "shared=-1", "shared=all" ].each do |asked|
      get "/c/#{@shelf.slug}/api/drawing?#{asked}"
      assert_response :bad_request, asked
    end
  end

  test "another size is another answer, the same is known" do
    get "/c/#{@shelf.slug}/api/drawing?documents=3"
    etag = response.etag
    { "documents=3" => :not_modified, "documents=4" => :success, "documents=3&shared=60" => :success }.each do |asked, status|
      get "/c/#{@shelf.slug}/api/drawing?#{asked}", headers: { "HTTP_IF_NONE_MATCH" => etag }
      assert_response status, asked
    end
  end

  test "names beyond those that are listed lead under the limit" do
    Htmseek::Settings.set("core", "column_values", 3, by: "me@example.org")
    fill_crowd({ "fern" => 15, "moss" => 15, "ivy" => 15, "yarrow" => 5 })
    answer = ask_with("")

    assert_equal [ [ "name.plant.yarrow", 5 ] ], answer["suggestions"].map { it.values_at("filter", "count") }
  end

  test "when nothing leads under the limit, what narrows well is offered with its number" do
    fill_crowd({ "fern" => 15 })
    answer = ask_with("")

    assert_equal [ [ "name.plant.fern", 15 ] ], answer["suggestions"].map { it.values_at("filter", "count") }
    assert_equal 15, ask_with("f=name.plant.fern")["total"]
  end

  test "the number of queries does not grow with what is drawn, also with a finder" do
    freeze_time # a collection tells of itself again after some seconds, which is a query more
    # One that answers from what it keeps, as a finder has to
    kept = SPELLINGS.keys.to_h { [ it, spelled_finder([]).call(@shelf, it, 1_000) ] }
    with_finder(->(_, value, limit) { kept.fetch(value, []).first(limit) }) do
      queries_of("q=lawn") # what is looked up once for all requests
      # All with words: a list in no order of matching is put in order by date, which is a statement of its own
      few, many = queries_of("q=loam"), queries_of("q=shade")
      shelve_two_long

      assert_equal [ QUERIES, QUERIES, QUERIES ], [ few, many, queries_of("q=shade&y=1000-3000") ]
    end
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
    def sized(asked) = ask_with(asked)

    def thing(answer, filter) = answer["shared"]&.find { it["filter"] == filter }

    # With the models answering when the query asks one
    def answer_to(query)
      return ask_with(query) unless query.include?("m=1")

      with_models do
        get "/c/#{@shelf.slug}/api/drawing?#{query}"
        JSON.parse(response.body)
      end
    end

    def with_a_model_that_answers(answers)
      Htmseek::ResultSet::Asking.reset!
      Htmseek::Memory.reset!
      with_models do
        real, left = HTM.config.embedding_generator, answers
        HTM.config.embedding_generator = ->(*given) { (left -= 1) < 0 ? raise("gone") : real.call(*given) }
        yield
      end
    end

    # Who is on a book, under every way the name is written
    def spelled_finder(calls)
      lambda do |collection, value, limit|
        calls << value
        names = SPELLINGS.fetch(value, [ value ])
        Document.where(collection_id: collection.id).order(:id).all.select { it.details["people"].to_a.pluck("name").intersect?(names) }.map(&:id).first(limit)
      end
    end

    def assert_every_click_gives_its_number(query)
      answer_to(query)["shared"].to_a.each do |one|
        chosen = [ query, URI.encode_www_form(f: one["filter"]) ].reject(&:empty?).join("&")
        assert_equal one["documents"].size, answer_to(chosen)["total"], "#{query}: #{one["filter"]}"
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

    # Thirty books that are alike but for their room and what they name, in place of the shelf, with the fewest that can be drawn
    #
    # @param names [Hash{String => Integer}] a plant => how many of the books name it
    def fill_crowd(names, rooms: { "hall" => 30 })
      Htmseek::Settings.set("core", "graph_limit", 10, by: "me@example.org")
      @shelf = make_collection("Crowd", domain: "garden")
      source = attach_shelf(collection: @shelf, where: "crowd", limit: 50)
      rooms.flat_map { |room, held| [ room ] * held }.each_with_index do |room, number|
        Htmseek::Shelf.items("crowd")["crowd-#{number}"] = { title: "Crowd #{number}", text: "Bed #{number} is one of many.", room: }
      end
      read(source)
      books = Document.where(collection_id: @shelf.id).order(:id).all
      names.each { |name, held| books.first(held).each { mention(it.node_ids.first, name => "plant") } }
      @shelf.refresh
    end

    # "people" as a list of who is on each book, found by the block
    def with_finder(finder, &)
      registry = Htmseek.registry
      all = registry.method(:facets_for)
      replaced = ->(**asked) { all.call(**asked).map { it.key == "authors" ? it.with(ids: finder, means: nil) : it } }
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
      seen.size
    ensure
      HTM.db.loggers.delete(logger)
    end
end
