require "test_helper"
require "support/narrowing"

# What a plugin may ask about a search, and about the documents of a collection. In a database, without a model
class SearchTest < ActiveSupport::TestCase
  include Narrowing

  setup { fill_shelves }

  def search(string = "", plugin: "shelf") = Htmseek::Search.new(result(string), plugin:)

  test "it says how many match, which, and whether those are all" do
    all, shade = search, search("q=shade")

    assert_equal [ 12, true, true, true ], [ all.total, all.exact?, all.complete?, all.everything? ]
    assert_equal [ { query: "q=shade", total: 6 }, false, false, nil ], [ shade.about, shade.everything?, shade.by_meaning?, shade.trouble ]
    assert_equal %i[ferns hostas ivies mint mosses notes], keys(shade.ids).sort
    assert_predicate search("q=shade&m=1"), :by_meaning?
  end

  test "the limit is HTM's, and above it the ids are not all" do
    assert_equal Htmseek::ResultSet::KEPT, Htmseek::Search.limit
    stub_const(Htmseek::ResultSet, :KEPT, 4) do
      assert_equal [ 4, false ], [ Htmseek::Search.limit, search.complete? ]
    end
  end

  test "the values that are chosen have their filters, and a value gets the filter that chooses it" do
    chosen = search("f=facet.room.hall&f=facet.keywords.sun&f=facet.room.attic").chosen("room")

    assert_equal [ [ "hall", "facet.room.hall" ], [ "attic", "facet.room.attic" ] ], chosen.map { [ it.value, it.filter ] }
    assert_equal [ "facet.room.hall", nil ], [ search.filter("room", "hall"), search.filter("room", "x" * 501) ]
  end

  test "the stored values of a facet are counted among the documents that match" do
    counted = search("q=shade").count("keywords")

    assert_equal [ { "shade" => 3, "damp" => 3, "herb" => 1 }, false ], [ counted.values, counted.capped ]
    stub_const(Htmseek::ResultSet, :KEPT, 2) { assert_equal 2, search.count("keywords").values.size }
  end

  test "how many are left with a value, and which of some documents match" do
    shade = search("q=shade")

    assert_equal [ 3, 0, 0 ], [ shade.total_with("room", "hall"), shade.total_with("room", "cellar"), shade.total_with("room", "x" * 501) ]
    assert_equal ids(:ferns, :mint).to_set, shade.among(ids(:ferns, :lilies, :mint))
    stub_const(Htmseek::ResultSet, :KEPT, 2) { assert_equal ids(:ferns, :mint, :ivies).to_set, shade.among(ids(:ferns, :lilies, :mint, :ivies, :roses)) }
    full = search(Array.new(20) { "f=facet.keywords.shade" }.join("&") + "&" + Array.new(19) { "f=facet.lacks.x#{it}" }.join("&"))
    assert_empty full.among(ids(:ferns)), "twenty filters are no reason to refuse"
    assert_equal ids(:ferns).to_set, search("f=only..#{ids(:ferns, :mint).join("-")}").among(ids(:ferns, :lilies)), "only what the search has"
    assert_raises(Htmseek::Query::Malformed) { search(Array.new(20) { "f=facet.keywords.k#{it}" }.join("&")).total_with("room", "hall") }
  end

  test "how many values a list shows is the installation's" do
    Htmseek::Settings.set("core", "column_values", 9, by: "me@example.org")

    assert_equal 9, search.column_values
  end

  test "suggestions are those of the results" do
    Htmseek::Settings.set("core", "graph_limit", 10, by: "me@example.org")

    assert_equal result.suggestions.map(&:to_h), search.suggestions
    assert_kind_of Hash, search.suggestions.first
  end

  test "what is worked out of a search is made once for all its pages, and again for another search" do
    made = []
    work = ->(string) { search(string).keep(:names) { made.push(string).size } }

    assert_equal [ 1, 1, 2, 1 ], [ work.call("q=shade"), work.call("q=shade&p=2"), work.call("q=sun"), work.call("q=shade") ]
    @shelf.changed_now!
    assert_equal 3, search("q=shade").keep(:names) { made.push("again").size }
  end

  test "the cards of documents have date, title and people, by number, and only of this collection" do
    fill_attic
    theirs = Document.where(collection_id: @attic.id).select_map(:id)
    cards  = search.documents.cards([ *ids(:roses, :ferns, :notes), *theirs ])

    assert_equal ids(:roses, :ferns, :notes).sort, cards.map(&:id)
    roses = cards.find { it.title == "Roses" }
    assert_equal [ Date.new(2005, 4, 1), %w[Ann Cy], [ [], [] ] ], [ roses.date, roses.people.map(&:name), roses.people.map(&:places) ]
    assert_equal [ nil, [] ], cards.find { it.title == "Notes" }.then { [ it.date, it.people ] }
    Htmseek::Memory::Store.new(@shelf).forget(named(:ferns), by: "me@example.org")
    assert_empty Htmseek::Library.of(@shelf.refresh).cards(ids(:ferns))
  end

  test "the people of a collection are of the documents that a search finds and that name somebody" do
    people = Htmseek::Library.of(@shelf).people

    assert_equal BOOKS.size - 1, people.size
    assert_equal [ %w[Ann Bo], Htmseek::Person ], people.fetch(ids(:ferns).first).then { [ it.map(&:name), it.first.class ] }
    assert_not people.key?(ids(:notes).first)
    Htmseek::Memory::Store.new(@shelf).forget(named(:ferns), by: "me@example.org")
    assert_not Htmseek::Library.of(@shelf.refresh).people.key?(ids(:ferns).first)
  end

  test "what is worked out of a collection is kept until it changes" do
    made = 0
    2.times { Htmseek::Library.of(@shelf, plugin: "shelf").keep(:census) { made += 1 } }
    assert_equal 1, made
    @shelf.changed_now!
    assert_equal 2, Htmseek::Library.of(@shelf, plugin: "shelf").keep(:census) { made += 1 }
  end

  test "what one plugin keeps under a name is not what another keeps under it" do
    of = ->(plugin) { Htmseek::Library.of(@shelf, plugin:) }

    assert_equal %w[shelf ward shelf], [ of["shelf"].keep(:people) { "shelf" }, of["ward"].keep(:people) { "ward" }, of["shelf"].keep(:people) { "again" } ]
    assert_equal %w[shelf ward shelf], [ search(plugin: "shelf").keep(:people) { "shelf" }, search(plugin: "ward").keep(:people) { "ward" }, search(plugin: "shelf").keep(:people) { "again" } ]
    assert_equal "shelf", search.documents.keep(:people) { "again" }, "the library of a search is that plugin's"
  end

  test "nothing is kept for somebody who does not say who it is, and the sentence says how" do
    [ -> { Htmseek::Library.of(@shelf).keep(:people) { 1 } }, -> { Htmseek::Search.new(result).keep(:people) { 1 } } ].each do |nameless|
      assert_match 'Htmseek::Library.of(collection, plugin: "shelf")', assert_raises(ArgumentError, &nameless).message
    end
    assert_equal 12, Htmseek::Library.of(@shelf).people.size + 1, "reading needs no name"
  end

  test "what a block works out after a model stopped answering is given, and not kept" do
    troubles = []
    silenced = lambda do
      result("q=shade").tap { |set| set.define_singleton_method(:trouble) { troubles.first } }.then { Htmseek::Search.new(it, plugin: "shelf") }
    end
    # The block asks the search again, as a panel does, and the model fails then
    given = silenced.call.keep(:names) { troubles.push("The model did not answer.") && "of the words alone" }
    troubles.clear

    assert_equal [ "of the words alone", "of the meaning" ], [ given, silenced.call.keep(:names) { "of the meaning" } ]
  end
end
