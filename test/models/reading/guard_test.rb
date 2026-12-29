require "test_helper"
require "support/scripted_source"

# What must be asked before documents are forgotten, however the losses are spread over readings
class ReadingGuardTest < ActiveSupport::TestCase
  include ScriptedSource

  setup do
    @source = make_source("one")
    @source.update(limit: 200, own_settings: { when_deleted: "forget" })
  end

  # ── after the place or the settings were changed ──

  test "two incomplete readings after a change do not make up for a complete one" do
    scripted(keys(1..4))
    change(where: "two")
    2.times { scripted(keys(1..2), complete: false) }
    reading = scripted(keys(1..3))

    assert_equal [ true, 0, [] ], [ reading.held?, reading.gone, forgotten ]
  end

  test "nor does one, when the last reading before the change was incomplete too" do
    scripted(keys(1..4))
    scripted(keys(1..4), complete: false)
    change(where: "two")
    scripted(keys(1..2), complete: false)

    assert_predicate scripted(keys(1..3)), :held?
  end

  test "a complete listing of which a part was left over settles nothing" do
    scripted(keys(1..12))
    change(where: "two")
    assert_equal 8, scripted(keys(1..12), stamp: "2", few: 4).left_over
    reading = scripted({ **keys(1..12).index_with { "New." }, **keys(8..12).index_with(GONE) }, stamp: "2")

    assert_equal [ true, [] ], [ reading.held?, forgotten ]
  end

  test "nor does one in which something was in doubt or could not be read" do
    [ { doubt: "it was slow" }, IOError.new("odd") ].each_with_index do |answer, turn|
      @source = make_source("place#{turn}").tap { it.update(own_settings: { when_deleted: "forget" }) }
      scripted(keys(1..4))
      change(where: "other#{turn}")
      scripted({ **keys(1..3).index_with { "New." }, "d004" => answer }, stamp: "2")
      assert_predicate scripted(keys(1..3), stamp: "2"), :held?, answer.inspect
    end
  end

  test "a source that never lists all it has is settled by a reading that left nothing open" do
    scripted(keys(1..4), complete: false)
    change(where: "two")
    scripted(keys(1..4), stamp: "2", complete: false, few: 2)
    assert_predicate Source[@source.id], :looks_elsewhere?
    scripted(keys(1..4), stamp: "2", complete: false)
    refute_predicate Source[@source.id], :looks_elsewhere?
  end

  # ── losses that are spread over several readings ──

  test "documents that all answer that they are gone are not lost a budget at a time" do
    scripted(keys(1..40))
    4.times do
      reading = scripted(keys(1..40).index_with(GONE), stamp: "2", few: 12)
      assert_equal [ 0, [] ], [ reading.gone, forgotten ]
      assert_predicate question, :undecided?
    end
    assert_equal 40, question.missing.count
    assert_equal 40, question.confirm(by: "ann@example.org")
    assert_equal keys(1..40), forgotten
  end

  test "nor a few at a time, when the budget is small" do
    scripted(keys(1..40))
    5.times { scripted(keys(1..40).index_with(GONE), stamp: "2", few: 3) }
    assert_empty forgotten
  end

  test "a question survives the readings after it, until somebody has decided" do
    scripted(keys(1..40))
    answers = { **keys(1..16).index_with { "New." }, **keys(17..40).index_with(GONE) }
    assert_equal 24, scripted(answers, stamp: "2").missing.count
    scripted({ **answers, **keys(1..16).index_with { "Newer." } }, stamp: "3", few: 24)
    assert_equal [ 24, [] ], [ question.missing.count, forgotten ]
    scripted(keys(1..16), stamp: "3", complete: false)
    assert_equal [ 24, [] ], [ question.missing.count, forgotten ]

    assert_equal 24, question.confirm(by: "ann@example.org")
    assert_nil question
  end

  test "a source has one question at a time, and none when everything is back" do
    scripted(keys(1..12))
    3.times { scripted([]) }
    assert_equal 1, Reading.where(source_id: @source.id, held: true, decision: nil).count
    scripted(keys(1..12))
    assert_nil question
    assert_equal 0, Reading.where(source_id: @source.id, held: true, decision: nil).count
  end

  test "a question about what a complete listing missed is not lost to one that is not complete" do
    scripted(keys(1..12))
    first = scripted(keys(1..3))
    scripted({ **keys(1..2).index_with { "Text." }, "d003" => GONE }, stamp: "2", complete: false)

    assert_equal [ first.id, [] ], [ question.id, forgotten ]
    assert_equal 9, question.missing.count
  end

  test "some pages of a large source that are gone are lost without a question" do
    scripted(keys(1..40))
    reading = scripted({ **keys(1..32).index_with { "New." }, **keys(33..40).index_with(GONE) }, stamp: "2")
    assert_equal [ false, 8, keys(33..40) ], [ reading.held?, reading.gone, forgotten ]
  end

  test "what a listing calls gone counts like every other loss" do
    scripted(keys(1..12))
    reading = scripted({ **keys(1..5).index_with { "Text." }, **keys(6..12).index_with({ gone: true }) }, complete: false)
    assert_equal [ true, [], 7 ], [ reading.held?, forgotten, reading.missing.count ]

    @source = make_source("small")
    scripted(keys(1..3))
    assert_equal 3, scripted(keys(1..3).index_with({ gone: true }), complete: false).gone, "fewer than ten are lost, as before"
  end

  test "a key that is listed as there and as gone is neither fetched nor lost" do
    scripted(keys(1..4))
    both    = [ {}, { gone: true } ].map { Htmseek::Entry.new(key: "d001", stamp: "2", **it) }
    listing = ->(entries) { Htmseek::Listing.new(entries:, complete: false) }
    [ both, both.reverse ].each do |entries|
      reading = Source[@source.id].add_reading({}).take(listing.(entries), reader: nil)
      assert_equal [ 0, 1, [] ], [ reading.gone, reading.failed, forgotten ]
      assert_match(/d001.*there and gone/, reading.error)
    end
  end

  # ── what comes back ──

  test "a forgotten page that is not asked for again, or gives no answer, stays forgotten" do
    scripted(keys(1..12))
    scripted({ **keys(1..12).index_with { "Text." }, "d001" => { gone: true } })
    dead = ->(answer) { { **keys(1..12).index_with { "New." }, "d001" => answer } }
    scripted(dead.(GONE), stamp: "2")
    travel(2.hours)
    scripted(dead.(GONE), stamp: "2", few: 0)
    assert_equal [ %w[d001], false ], [ forgotten, there.include?("d001") ]
    [ IOError.new("odd"), SKIP ].each do |answer|
      travel(3.days)
      2.times { scripted(dead.(answer), stamp: "2") }
      assert_equal [ %w[d001], false ], [ forgotten, there.include?("d001") ], answer.inspect
    end
    travel(40.days)
    scripted(dead.("It is back."), stamp: "2")
    assert_equal [ [], true ], [ forgotten, there.include?("d001") ]
  end

  # ── what is asked for again ──

  test "after a changed setting a skipped document is asked for again, once" do
    scripted({ large: SKIP, text: "Text." })
    scripted({ large: SKIP, text: "Text." })
    assert_empty asked
    change(where: "two")
    scripted({ large: SKIP, text: "Text." }, few: 0)
    2.times { scripted({ large: SKIP, text: "Text." }, complete: false) }
    assert_empty asked, "it was asked for once with the new setting"
    change(where: "three")
    assert_equal 1, scripted({ large: "It is read now.", text: "Text." }).added
  end


  test "and after another version of its plugin" do
    scripted({ large: IOError.new("odd") })
    scripted({ large: "Text." })
    assert_empty asked
    Htmseek.registry.stub(:version_of, "9.9") { assert_equal 1, scripted({ large: "Text." }).added }
  end

  test "what failed waits a day at the most, though it failed twenty times" do
    20.times do
      travel(25.hours)
      scripted({ odd: IOError.new("odd") })
      assert_equal %w[odd], asked
    end
  end

  test "what is skipped takes no place while there is time" do
    @source.update(limit: 5)
    reading = scripted({ **keys(1..500, "scan").index_with(SKIP), **keys(1..12, "text").index_with { "Text." } })
    assert_equal [ 5, 500, 7 ], [ reading.added, reading.skipped, reading.left_over ]
    assert_equal 5, scripted({ **keys(1..500, "scan").index_with(SKIP), **keys(1..12, "text").index_with { "Text." } }).added
  end
end
