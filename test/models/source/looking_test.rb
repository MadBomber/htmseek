require "test_helper"
require "support/shelves"

# After a source looks elsewhere, or for something else, nothing is lost without a question
class SourceLookingTest < ActiveSupport::TestCase
  include Shelves

  setup do
    @source = make_source("one")
    @source.update(own_settings: { when_deleted: "forget" })
    list("a", "b", "c", "d")
  end

  def list(*keys, complete: true, now: Source[@source.id])
    entries = keys.map { Htmseek::Entry.new(key: it, stamp: "1", document: Htmseek::Document.new(title: it, text: "Text #{it}.")) }
    now.add_reading({}).take(Htmseek::Listing.new(entries:, complete:), reader: nil).refresh
  end

  def reading_of(shelf) = Source[shelf.id].then { |now| now.add_reading({}).take(now.reader.list) }.refresh

  def forgotten = @source.candidates.dropped.select_order_map(:key)

  def change(**) = Source[@source.id].update(**)

  test "one of four that is missing is forgotten, but not when its place was changed" do
    assert_equal 1, list("a", "b", "c").gone
    change(where: "two")
    reading = list("a", "b")
    assert_equal [ true, 0, %w[d] ], [ reading.held?, reading.gone, forgotten ]
    assert_predicate list("a", "b"), :held?, "it asks until somebody has decided"

    assert_equal 1, Source[@source.id].held_reading.confirm(by: "ann@example.org")
    assert_equal [ 1, %w[b c d] ], [ list("a").gone, forgotten ]
  end

  test "a setting that decides what is listed does the same" do
    shelf = attach_shelf(when_deleted: "forget")
    put(ferns: "Shade.", hostas: "Slugs.", moss: "Damp.")
    reading_of(shelf)
    shelf.refresh.update(own_settings: { when_deleted: "forget", order: "year" })
    books.delete("moss")

    assert_predicate reading_of(shelf), :held?
    assert_not book("moss", shelf).forgotten?
  end

  test "one that decides what becomes of documents, or how much is read, does not" do
    shelf = attach_shelf(when_deleted: "keep")
    put(ferns: "Shade.", hostas: "Slugs.", moss: "Damp.")
    reading_of(shelf)
    shelf.refresh.update(own_settings: { when_deleted: "forget", when_changed: "replace", reading_minutes: 5, reading_megabytes: 7, limit: 9 })
    books.delete("moss")

    assert_equal [ false, 1 ], reading_of(shelf).then { [ it.held, it.gone ] }
    assert_predicate book("moss", shelf), :forgotten?
  end

  test "a complete reading that finds everything settles it, incomplete ones do not" do
    change(where: "two")
    2.times { list("a", "b", complete: false) }
    assert_predicate list("a", "b", "c"), :held?

    list("a", "b", "c", "d")
    assert_equal 1, list("a", "b", "c").gone
  end

  test "a place that is changed while a reading goes on, or before somebody decides, is asked about" do
    going_on = Source[@source.id]
    change(where: "two")
    list("a", "b", "c", "d", now: going_on)
    held = list("a", "b", "c")
    assert_predicate held, :held?
    change(where: "three")
    held.refresh.confirm(by: "ann@example.org")
    assert_predicate list("a", "b"), :held?
  end

  test "of a source that was read before this was noted, a change is one too" do
    Source.where(id: @source.id).update(read_with: nil)
    refute_predicate Source[@source.id], :looks_elsewhere?
    change(where: "two")
    assert_predicate list("a", "b", "c"), :held?
  end

  test "of such a source, a setting that decides nothing of what is listed is no change" do
    shelf = attach_shelf(when_deleted: "forget")
    put(ferns: "Shade.")
    reading_of(shelf)
    Source.where(id: shelf.id).update(read_with: nil, failures: 2)
    shelf.refresh.update(own_settings: { when_deleted: "forget", reading_minutes: 5 })

    assert_equal [ nil, 0 ], shelf.refresh.then { [ it.read_with, it.failures ] }, "what took too long may go well now"
    shelf.update(own_settings: { when_deleted: "forget", order: "year" })
    assert_equal "", shelf.refresh.read_with
  end
end
