require "test_helper"

# After a source looks elsewhere, or for something else, nothing is lost without a question
class SourceLookingTest < ActiveSupport::TestCase
  setup do
    @source = make_source("one")
    @source.update(own_settings: { when_deleted: "forget" })
    read("a", "b", "c", "d")
  end

  def read(*keys, complete: true, now: Source[@source.id])
    entries = keys.map { Htmseek::Entry.new(key: it, stamp: "1", document: Htmseek::Document.new(title: it, text: "Text #{it}.")) }
    now.add_reading({}).take(Htmseek::Listing.new(entries:, complete:), reader: nil).refresh
  end

  def forgotten = @source.candidates.dropped.select_order_map(:key)

  def change(**) = Source[@source.id].update(**)

  test "one of four that is missing is forgotten, but not when its place was changed" do
    assert_equal 1, read("a", "b", "c").gone
    change(where: "two")
    reading = read("a", "b")
    assert_equal [ true, 0, %w[d] ], [ reading.held?, reading.gone, forgotten ]
    assert_predicate read("a", "b"), :held?, "it asks until somebody has decided"

    assert_equal 1, Source[@source.id].held_reading.confirm(by: "ann@example.org")
    assert_equal [ 1, %w[b c d] ], [ read("a").gone, forgotten ]
  end

  test "settings that decide what is listed do the same, and others do not" do
    other = Source[@source.id].tap { it.overrides = it.overrides.merge("when_deleted" => "keep", "reading_minutes" => 5, "limit" => 9) }.save
    refute_predicate other, :looks_elsewhere?
    Htmseek::Settings.stub(:section, { **other.settings, "endings" => "txt" }) { assert_predicate Source[@source.id], :looks_elsewhere? }
  end

  test "a reading after which nothing is missing settles it, one that lists only a part does not" do
    change(where: "two")
    read("a", complete: false)
    assert_predicate Source[@source.id], :looks_elsewhere?
    read("a", "b", "c", "d")
    refute_predicate Source[@source.id], :looks_elsewhere?
    assert_equal 1, read("a", "b", "c").gone
  end

  test "a place that is changed while a reading goes on, or before somebody decides, is asked about" do
    going_on = Source[@source.id]
    change(where: "two")
    read("a", "b", "c", "d", now: going_on)
    held = read("a", "b", "c")
    assert_predicate held, :held?
    change(where: "three")
    held.refresh.confirm(by: "ann@example.org")
    assert_predicate read("a", "b"), :held?
  end

  test "of a source that was read before this was noted, a change is one too" do
    Source.where(id: @source.id).update(read_with: nil)
    refute_predicate Source[@source.id], :looks_elsewhere?
    change(where: "two")
    assert_predicate read("a", "b", "c"), :held?
  end
end
