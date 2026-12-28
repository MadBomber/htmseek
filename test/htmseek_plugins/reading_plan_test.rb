# frozen_string_literal: true

require_relative "plugin_helper"

class ReadingPlanTest < Minitest::Test
  Known = Htmseek::Reading::Known

  def known(key, stamp = "1", **) = Known.new(key:, stamp:, **)

  def entry(key, stamp = "1", **) = Htmseek::Entry.new(key:, stamp:, **)

  def plan(entries, known = [], complete: true, limit: nil)
    Htmseek::Reading::Plan.for(listing: Htmseek::Listing.new(entries:, complete:), known:, limit:)
  end

  # What the plan does with each, as keys; empty parts left out
  def parts(plan) = plan.to_h.except(:held).transform_values { |all| all.map { it.is_a?(String) ? it : it.key } }.reject { |_, keys| keys.empty? }

  def test_an_unknown_key_is_new_up_to_the_limit
    entries = %w[a b c].map { entry(it) }

    assert_equal({ new: %w[a b], left_over: %w[c] }, parts(plan(entries, limit: 2)))
    assert_equal({ left_over: %w[a b c] }, parts(plan(entries, limit: 0)))
    assert_equal({ new: %w[a b c] }, parts(plan(entries)))
  end

  def test_the_stamp_says_whether_it_must_be_fetched
    entries = [ entry("same"), entry("other", "2"), entry("unsaid", nil) ]

    assert_equal({ changed: %w[other unsaid], seen: %w[same] }, parts(plan(entries, [ known("same"), known("other"), known("unsaid", nil) ])))
  end

  def test_what_changed_does_not_count_towards_the_limit
    assert_equal({ new: %w[b], changed: %w[a] }, parts(plan([ entry("a", "2"), entry("b") ], [ known("a") ], limit: 1)))
  end

  def test_what_another_source_has_is_not_imported_again
    assert_equal({ seen: %w[a b] }, parts(plan([ entry("a", "2"), entry("b", nil) ], [ known("a", nil, listed: false), known("b", nil, listed: false) ])))
  end

  def test_what_a_person_forgot_is_never_fetched
    assert_equal({ seen: %w[a b] }, parts(plan([ entry("a", "2"), entry("b", nil) ], %w[a b].map { known(it, forgotten_by: "me@example.org") })))
  end

  def test_what_the_source_forgot_comes_back
    away = known("a", gone: true, forgotten_by: "source:3")

    assert_equal({ seen: %w[a], returned: %w[a] }, parts(plan([ entry("a") ], [ away ])))
    assert_equal({ changed: %w[a], returned: %w[a] }, parts(plan([ entry("a", "2") ], [ away ])))
  end

  def test_what_one_source_forgot_comes_back_through_another
    assert_equal({ seen: %w[a], returned: %w[a] }, parts(plan([ entry("a") ], [ known("a", nil, listed: false, forgotten_by: "source:3") ])))
  end

  def test_what_was_gone_but_kept_or_forgotten_by_a_person_does_not_come_back
    all = [ known("kept", gone: true), known("person", gone: true, forgotten_by: "me@example.org") ]

    assert_equal({ seen: %w[kept person] }, parts(plan([ entry("kept"), entry("person") ], all)))
  end

  def test_what_is_missing_from_a_complete_listing_is_gone
    all = [ known("a"), known("b") ]

    assert_equal({ seen: %w[a], gone: %w[b] }, parts(plan([ entry("a") ], all)))
    assert_equal({ seen: %w[a] }, parts(plan([ entry("a") ], all, complete: false)))
  end

  def test_what_the_source_calls_gone_is_gone_in_any_listing
    assert_equal({ gone: %w[a] }, parts(plan([ entry("a", gone: true) ], [ known("a") ], complete: false)))
    assert_empty parts(plan([ entry("x", gone: true) ], [], complete: false))
  end

  def test_what_is_gone_already_or_only_elsewhere_is_not_gone_again
    assert_equal({ new: %w[x] }, parts(plan([ entry("x") ], [ known("a", gone: true), known("b", listed: false) ])))
  end

  def test_a_key_listed_twice_is_one_document = assert_equal({ new: %w[a] }, parts(plan([ entry("a"), entry("a", "2") ])))

  def test_an_empty_listing_is_held
    held = plan([], [ known("a") ])

    assert held.held
    assert_empty held.gone
    refute plan([]).held, "nothing was known, so nothing is missing"
    refute plan([], [ known("a") ], complete: false).held
  end

  def test_a_listing_that_lost_more_than_half_of_ten_is_held
    ten  = (0..9).map { known(it.to_s) }
    left = ->(count) { plan((0...count).map { entry(it.to_s) } + [ entry("x") ], ten) }

    refute left[5].held
    assert_equal 5, left[5].gone.size
    assert left[4].held
    assert_equal({ new: %w[x], seen: %w[0 1 2 3] }, parts(left[4]))
  end

  def test_fewer_than_ten_may_all_be_replaced
    refute plan([ entry("x") ], (1..9).map { known(it.to_s) }).held
  end
end

# The fake source, read again and again
class ReadingTheShelfTest < Minitest::Test
  Shelf = Htmseek::Shelf

  def setup
    Shelf.reset!
    %w[a b c].each { Shelf.items[it] = { title: it, text: it } }
    @before = list
  end

  def teardown = Shelf.reset!

  def list = Shelf::Source.new(Htmseek::Attached.new(id: 1, name: "Main", where: "main")).list

  def plan = Htmseek::Reading::Plan.for(listing: list, known: @before.entries.map { Htmseek::Reading::Known.new(key: it.key, stamp: it.stamp) }, limit: nil)

  def test_add_edit_and_remove
    Shelf.items["d"] = { title: "d", text: "d" }
    Shelf.items["a"] = { title: "a", text: "other" }
    Shelf.items.delete("b")

    assert_equal [ %w[d], %w[a], %w[c], %w[b] ], [ plan.new.map(&:key), plan.changed.map(&:key), plan.seen.map(&:key), plan.gone ]
  end

  def test_an_emptied_shelf_is_held_and_an_incomplete_one_loses_nothing
    Shelf.items.clear
    assert plan.held

    Shelf.complete = false
    refute plan.held
    assert_empty plan.gone
  end
end
