# frozen_string_literal: true

require_relative "plugin_helper"

class ReadingPlanTest < Minitest::Test
  Known = Htmseek::Reading::Known

  def known(key, stamp = "1", **) = Known.new(key:, stamp:, **)

  def entry(key, stamp = "1", **) = Htmseek::Entry.new(key:, stamp:, **)

  def listing(entries, complete: true) = Htmseek::Listing.new(entries:, complete:)

  def plan(entries, known = [], complete: true, **)
    Htmseek::Reading::Plan.for(listing: listing(entries, complete:), known:, **)
  end

  # What the plan does with each, as keys; empty parts left out
  def parts(plan) = plan.to_h.except(:held).transform_values { |all| all.map { it.is_a?(String) ? it : it.key } }.reject { |_, keys| keys.empty? }

  def test_an_unknown_key_is_new = assert_equal({ new: %w[a b c] }, parts(plan(%w[a b c].map { entry(it) })))

  def test_the_stamp_says_whether_it_must_be_fetched
    entries = [ entry("same"), entry("other", "2"), entry("unsaid", nil) ]

    assert_equal({ changed: %w[other unsaid], seen: %w[same] }, parts(plan(entries, [ known("same"), known("other"), known("unsaid", nil) ])))
  end

  def test_the_source_is_asked_for_new_and_changed_ones_in_turns
    entries = [ *%w[a b c].map { entry(it, "2") }, *%w[x y].map { entry(it) } ]
    assert_equal %w[a x b y c], plan(entries, %w[a b c].map { known(it) }).to_fetch.map(&:key)
  end

  def test_those_that_were_asked_for_longest_ago_are_the_first
    all = { "a" => 3, "b" => 1, "c" => nil }.map { |key, at| known(key, nil, asked_at: at && Time.at(at)) }
    assert_equal %w[c b a], plan(%w[a b c].map { entry(it, nil) }, all).changed.map(&:key)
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

# What is remembered of keys that brought no document
class RefusedPlanTest < Minitest::Test
  Refused = Htmseek::Reading::Refused
  NOW     = Time.utc(2027, 1, 1)
  HOUR    = 3600

  def entry(key, stamp = "1", **) = Htmseek::Entry.new(key:, stamp:, **)
  def known(key, stamp = "1", **) = Htmseek::Reading::Known.new(key:, stamp:, **)

  # @param at [Integer, nil] seconds from now until it may be asked for again
  def refused(key, what = "skip", stamp: "1", at: HOUR, **) = Refused.new(key:, what:, reason: "no text", stamp:, next_try_at: at && (NOW + at), **)

  # @return [Hash{Symbol => Array<String>}] what the plan does with each, empty parts left out
  def parts(entries, known: [], refused: [], complete: true)
    plan = Htmseek::Reading::Plan.for(listing: Htmseek::Listing.new(entries:, complete:), known:, refused:, now: NOW)
    plan.to_h.except(:held).transform_values { |all| all.map { it.is_a?(String) ? it : it.key } }.reject { |_, keys| keys.empty? }
  end

  def test_those_that_waited_long_enough_are_asked_for_again_the_longest_first
    entries = %w[a b c d new].map { entry(it) }
    waited  = { "a" => -1, "b" => -3, "c" => -2, "d" => 1 }.map { |key, at| refused(key, "failed", at:) }

    assert_equal({ new: %w[new], again: %w[b c a], refused: %w[d] }, parts(entries, refused: waited))
  end

  def test_another_stamp_ends_it_at_once
    assert_equal({ again: %w[a] }, parts([ entry("a", "2") ], refused: [ refused("a") ]))
    assert_equal({ again: %w[a] }, parts([ entry("a", nil) ], refused: [ refused("a") ]))
    assert_equal({ refused: %w[a] }, parts([ entry("a", nil) ], refused: [ refused("a", stamp: nil) ]))
  end

  def test_a_known_document_that_is_skipped_or_failed_is_there_and_not_asked_for
    %w[skip failed].each do |what|
      assert_equal({ refused: %w[a] }, parts([ entry("a", "2") ], known: [ known("a") ], refused: [ refused("a", what, stamp: "2") ]))
    end
    assert_equal({ seen: %w[a] }, parts([ entry("a") ], known: [ known("a") ], refused: [ refused("a", stamp: "2") ]), "it is as it was again")
  end

  def test_one_that_was_forgotten_does_not_come_back_while_nobody_asks_for_it
    away = known("a", gone: true, forgotten_by: "source:3")

    assert_equal({ refused: %w[a] }, parts([ entry("a", "2") ], known: [ away ], refused: [ refused("a", stamp: "2") ]))
  end

  def test_what_said_that_it_is_gone_is_not_back_for_being_listed
    gone = refused("a", "gone", stamp: "2")

    assert_equal({ absent: %w[a] }, parts([ entry("a", "2") ], refused: [ gone ]))
    assert_equal({ absent: %w[a] }, parts([ entry("a", "2") ], known: [ known("a", gone: true) ], refused: [ gone ]))
    assert_equal({ changed: %w[a] }, parts([ entry("a", "2") ], known: [ known("a") ], refused: [ gone ]), "nothing was decided yet")
  end

  def test_what_is_in_doubt_is_neither_fetched_nor_lost
    doubtful = entry("a", doubt: "it was slow")

    assert_equal({ doubtful: %w[a], gone: %w[b] }, parts([ doubtful ], known: [ known("a"), known("b") ]))
    assert_equal({ doubtful: %w[a] }, parts([ doubtful ]))
  end

  def test_what_was_gone_or_only_elsewhere_is_not_back_while_it_is_in_doubt
    [ { gone: true }, { listed: false }, { gone: true, forgotten_by: "source:3" } ].each do |state|
      assert_equal({ absent: %w[a] }, parts([ entry("a", doubt: "it was slow") ], known: [ known("a", **state) ]))
    end
  end

  def test_a_doubt_keeps_nobody_waiting_when_it_is_over
    assert_equal({ new: %w[a] }, parts([ entry("a") ], refused: [ refused("a", "doubt", at: nil) ]))
  end

  # @param count [Integer] documents that are known, by their numbers
  # @param answers [Hash] ranges of numbers, or cut:
  # @return [Array(Integer, Boolean)] how many are gone, and whether a person has to look
  def losses(count, complete: false, entries: 1..count, cut: false, **answers)
    listing = Htmseek::Listing.new(entries: entries.map { entry(it.to_s) }, complete:)
    answers = Htmseek::Reading::Losses::Answers.new(cut:, **answers.transform_values { |numbers| numbers.map(&:to_s) })
    Htmseek::Reading::Losses.of(listing, (1..count).map { known(it.to_s) }, answers).then { [ it.gone.size, it.held ] }
  end

  def test_what_is_gone_when_it_is_asked_for_is_gone_in_any_listing
    assert_equal [ 1, false ], losses(1, asked: 1..1, away: 1..1)
    assert_equal [ 5, false ], losses(10, asked: 1..10, away: 1..5)
    [ true, false ].each { |complete| assert_equal [ 0, true ], losses(10, complete:, asked: 1..10, away: 1..6) }
  end

  def test_when_most_of_those_that_were_asked_for_are_gone_a_person_has_to_look
    assert_equal [ 0, true ], losses(1000, asked: 1..300, away: 1..300)
    assert_equal [ 0, true ], losses(1000, asked: 1..10, away: 1..6)
    assert_equal [ 5, false ], losses(1000, asked: 1..10, away: 1..5)
    assert_equal [ 9, false ], losses(1000, asked: 1..9, away: 1..9), "nine that changed, and all were removed"
    assert_equal [ 0, true ], losses(1000, asked: 1..3, away: 1..2, cut: true), "it might be all"
  end

  def test_what_an_earlier_reading_found_gone_counts_and_is_not_lost_by_this_one
    assert_equal [ 0, true ], losses(1000, asked: 601..1000, away: 601..700, before: 1..600)
    assert_equal [ 4, false ], losses(100, asked: 1..40, away: 1..4, before: 50..60)
  end

  def test_a_question_is_asked_about_any_loss_when_there_is_doubt
    one = Htmseek::Reading::Losses.new(gone: %w[a], held: false)
    assert_equal [ [], true ], one.doubted.then { [ it.gone, it.held ] }
    refute_predicate one.with(gone: []).doubted, :held
  end
end

# How long nobody asks again
class RefusedTest < Minitest::Test
  Refused = Htmseek::Reading::Refused
  NOW     = Time.utc(2027, 1, 1)
  HOUR    = 3600
  MONTH   = 30 * 24 * HOUR

  def refuse(what, stamp: "1", before: nil, now: NOW) = Refused.of(Htmseek::Entry.new(key: "a", stamp:), what, "no text", before:, now:)

  # @return [Integer] seconds that each of several tries in a row has to wait for the next
  def waits(what, count, **)
    (1..count).reduce([]) { |all, _| all << refuse(what, before: all.last, **) }.map { (it.next_try_at - NOW).to_i }
  end

  def test_nothing_to_keep_is_so_until_the_stamp_is_another_but_no_longer_than_a_month
    one = refuse("skip")

    assert one.waits?(Htmseek::Entry.new(key: "a", stamp: "1"), NOW + MONTH - 1)
    refute one.waits?(Htmseek::Entry.new(key: "a", stamp: "1"), NOW + MONTH)
    refute one.waits?(Htmseek::Entry.new(key: "a", stamp: "2"), NOW + 1)
  end

  def test_what_failed_and_what_has_no_stamp_waits_twice_as_long_each_time
    [ [ "failed", "1" ], [ "failed", nil ], [ "gone", "1" ], [ "skip", nil ] ].each do |what, stamp|
      assert_equal [ HOUR, 2 * HOUR, 4 * HOUR, 8 * HOUR ], waits(what, 4, stamp:)
    end
    assert_equal [ 24 * HOUR, MONTH, MONTH ], [ waits("failed", 60), waits("gone", 60), waits("skip", 60, stamp: nil) ].map(&:max)
  end

  def test_with_another_stamp_it_begins_anew
    assert_equal [ 1, 2, 1 ], [ refuse("failed"), refuse("failed", before: refuse("failed")), refuse("failed", stamp: "2", before: refuse("failed")) ].map(&:tries)
  end

  def test_a_doubt_keeps_nobody_waiting
    doubt = refuse("doubt")

    assert_nil doubt.next_try_at
    refute doubt.waits?(Htmseek::Entry.new(key: "a", stamp: "1"), NOW)
    assert_equal 1, refuse("failed", before: doubt).tries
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

  def plan = Htmseek::Reading::Plan.for(listing: list, known: @before.entries.map { Htmseek::Reading::Known.new(key: it.key, stamp: it.stamp) })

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

class SkipTest < Minitest::Test
  def test_a_skip_keeps_what_was_read_before_unless_it_says_otherwise
    assert_predicate Htmseek::Skip.new, :keep?
    assert_equal [ "no text in it", true ], (raise Htmseek::Skip, "no text in it" rescue [ $!.message, $!.keep? ])
    refute_predicate Htmseek::Skip.new("it is empty now", keep: false), :keep?
  end

  def test_keep_is_true_or_false
    [ nil, "no", 0 ].each { |keep| assert_match(/keep must be true or false/, assert_raises(ArgumentError) { Htmseek::Skip.new("odd", keep:) }.message) }
  end
end
