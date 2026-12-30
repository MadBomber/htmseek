require "test_helper"
require "support/narrowing"
require "htmseek/contracts"

# The made-up search that a plugin's tests are given, held to the real one: what it stands in for may change, it may not
class SearchesTest < ActiveSupport::TestCase
  include Narrowing

  Searches = Htmseek::Contracts::Searches

  test "it answers what a search answers, of what it was made up of" do
    search = Searches.of([ 3, 1, 2 ], "q=shade&f=facet.room.hall", values: { "room" => { "hall" => 3, "attic" => 1 } })

    assert_equal [ { query: "q=shade&f=facet.room.hall", total: 3 }, [ 3, 1, 2 ], true, true, false, false, nil, [] ],
                 [ search.about, search.ids, search.exact?, search.complete?, search.everything?, search.by_meaning?, search.trouble, search.suggestions ]
    assert_equal [ { "hall" => 3, "attic" => 1 }, false, {} ], [ *search.count("room").then { [ it.values, it.capped ] }, search.count("shelf").values ]
    assert_equal [ [ "hall", "facet.room.hall" ] ], search.chosen("room").map { [ it.value, it.filter ] }
    assert_equal "facet.room.attic", search.filter("room", "attic")
    assert Searches.of([]).everything?
  end

  test "what it is asked beyond its list is answered as said, and noted" do
    asked  = []
    search = Searches.of([ 1 ], "y=2000-", complete: false, exact: false, capped: true, left: { "attic" => 7 }, inside: [ 1, 5, 9 ], asked:, trouble: "The model did not answer.")

    assert_equal [ false, false, true, "The model did not answer." ], [ search.complete?, search.exact?, search.count("room").capped, search.trouble ]
    assert_equal [ 7, Set[5, 9] ], [ search.total_with("room", "attic"), search.among([ 4, 5, 9 ]) ]
    assert_equal %i[total documents], asked
  end

  test "the limit is what it is said to be within the block, and HTM's after it" do
    real = Htmseek::Search.limit

    assert_equal [ 2, real ], [ Searches.with_limit(2) { Htmseek::Search.limit }, Htmseek::Search.limit ]
    assert_equal real, (Searches.with_limit(2) { raise "stopped" } rescue Htmseek::Search.limit)
  end

  test "it has no documents and keeps nothing, and says so" do
    [ -> { Searches.of([ 1 ]).documents }, -> { Searches.of([ 1 ]).keep(:names) { 1 } } ].each do |asking|
      assert_match "made-up search has no documents", assert_raises(Searches::MadeUp, &asking).message
    end
  end

  test "it has nothing that the real set of documents does not have, called the same way" do
    fill_shelves
    real = result("q=shade")

    Searches::Set.public_instance_methods(false).each do |name|
      next if Searches::Set.members.include?(name) || %i[with to_h inspect hash eql? == deconstruct deconstruct_keys].include?(name)

      assert_respond_to real, name
      assert_equal real.method(name).parameters.map(&:first).grep_v(:key), Searches::Set.instance_method(name).parameters.map(&:first).grep_v(:keyrest), name
    end
  end

  test "a search asks the real set the questions that the made-up one answers, in the same shape" do
    fill_shelves
    real, made = Htmseek::Search.new(result("f=facet.room.hall")), Searches.of(ids(:ferns), "f=facet.room.hall", values: { "room" => { "hall" => 5 } }, left: { "sun" => 1 }, inside: ids(:ferns))

    [ real, made ].each do |search|
      assert_equal [ Hash, Integer, Set, Array, Array ],
                   [ search.count("room").values, search.total_with("keywords", "sun"), search.among(ids(:ferns)), search.chosen("room"), search.suggestions ].map(&:class), search.class
    end
  end
end
