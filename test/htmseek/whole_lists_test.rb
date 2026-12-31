require "test_helper"
require "support/narrowing"
require "support/whole_lists"

# What is counted is listed, also after documents came and went
class WholeListsTest < ActiveSupport::TestCase
  include Narrowing
  include WholeLists

  setup { fill_shelves }

  def store = Htmseek::Memory::Store.new(@shelf)
  def queries = [ "", "q=shade", "q=compost", "y=1998-2010", "f=facet.room.hall", "f=facet.room.loft", "f=facet.source.#{@main.id}", "f=facet.source.#{@other.id}", "f=term..beds%3Anorth", "f=term..beds%3Asouth" ]
  def listed(string) = total_and_listed(@shelf.refresh, string).last

  # Two books with the same words, on a shelf each: they are one memory
  #
  # @return [Array<Document>]
  def twins
    term = ->(code) { [ Htmseek::Term.new(vocabulary: "beds", code:, name: BEDS[code].first) ] }
    Htmseek::Shelf.items("main")["first"]   = { title: "Compost", text: "All about compost.", room: "hall", date: Date.new(2010, 1, 1), terms: term.("N") }
    Htmseek::Shelf.items("other")["second"] = { title: "Compost", text: "All about compost.", room: "loft", terms: term.("S") }
    [ @main, @other ].each { read(it) }
    [ book("first", @main), book("second", @other) ].tap { |one, other| assert_equal one.node_ids, other.node_ids }
  end

  test "each query lists as many as it counts" do
    assert_whole_lists(@shelf, *queries)
  end

  test "over several pages, each is listed once" do
    long = fill_long_shelf(books: 60)
    assert_equal [ 60, 3 ], Htmseek::ResultSet.new(Htmseek::Query.read("q=compost"), long).then { [ it.total, it.pages ] }
    assert_whole_lists(long, "", "q=compost", "q=compost&s=oldest", "y=1900-1940")

    Htmseek::Settings.set("core", "results_shown", 5, by: "me@example.org")
    twins
    store.forget(book("first", @main), by: "ann@example.org")
    assert_operator Htmseek::ResultSet.new(Htmseek::Query.new, @shelf.refresh).pages, :>, 2
    assert_whole_lists(@shelf, *queries)
  end

  test "when one of two documents with the same text is forgotten, the other is found in its place" do
    first, second = twins
    assert_equal [ first.id ], listed("q=compost")
    store.forget(first, by: "ann@example.org")

    assert_whole_lists(@shelf, *queries)
    assert_equal [ [ second.id ], [ second.id ], [], [], [] ], [ "q=compost", "f=facet.room.loft&f=term..beds%3Asouth", "q=compost&f=facet.room.hall", "q=compost&y=2010", "q=compost&f=term..beds%3Anorth" ].map { listed(it) }
    assert_equal [ second.id ], listed("q=compost&f=facet.source.#{@other.id}")

    without_models { store.restore(first) }
    assert_whole_lists(@shelf, *queries)
    assert_equal [ [ first.id ], [ first.id ] ], [ "q=compost", "q=compost&y=2010&f=term..beds%3Anorth" ].map { listed(it) }
  end

  test "the same when it is removed for good" do
    first, second = twins
    store.discard(Document.where(id: first.id))

    assert_whole_lists(@shelf, *queries)
    assert_equal [ [ second.id ], [] ], [ "q=compost", "q=compost&f=term..beds%3Anorth" ].map { listed(it) }
  end

  test "the same when it has another text" do
    first, second = twins
    without_models { store.store(first, Version.receive(first, "Something else.")) }

    assert_whole_lists(@shelf, *queries)
    assert_equal [ [ second.id ], [ first.id ] ], [ "q=compost&f=facet.room.loft", "q=something" ].map { listed(it) }
  end

  test "what an import left behind that broke off is not counted" do
    Htmseek::Settings.set("core", "whole_up_to", 1_000, by: "me@example.org")
    text = Array.new(4) { |part| "## Part #{part}\n\n#{"Volume one, part #{part}, is about compost. " * 24}" }.join("\n\n")
    Htmseek::Shelf.items("main")["volume"] = { title: "Volume", text:, room: "loft", date: Date.new(2010, 1, 1) }
    seen, note = 0, Piece.method(:note)
    Piece.stub(:note, ->(**how) { (seen += 1) == 3 ? raise("the power went") : note.call(**how) }) { assert_raises(RuntimeError) { read(@main) } }
    volume = Document.first(collection_id: @shelf.id, key: "volume")

    refute_predicate volume, :stored?
    assert_operator Piece.where(version_id: volume.versions.map(&:id)).count, :>, 0
    assert_whole_lists(@shelf, *queries)
    assert_empty listed("q=compost")

    without_models { store.store(volume, volume.versions.last) }
    assert_whole_lists(@shelf, *queries)
    assert_equal [ [ volume.id ] ] * 2, [ "q=compost", "y=2010&f=facet.room.loft" ].map { listed(it) }
  end
end
