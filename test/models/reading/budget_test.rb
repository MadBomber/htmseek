require "test_helper"

# What one reading may take: the rest comes with the next ones
class ReadingBudgetTest < ActiveSupport::TestCase
  MEGABYTE = 1_000_000

  # Gives for each key a text of a size, and notes how much it gave
  class Heavy
    attr_reader :asked

    def initialize(keys, size, stamp)
      @keys, @size, @stamp = keys, size, stamp
      @asked = []
    end

    def list = Htmseek::Listing.new(complete: true, entries: @keys.map { Htmseek::Entry.new(key: it, stamp: @stamp) })

    def fetch(entry)
      @asked << entry.key
      Htmseek::Document.new(title: entry.key, text: "#{@stamp} #{entry.key} ".ljust(@size, "word "))
    end
  end

  setup do
    @source = make_source
    @source.update(own_settings: { reading_megabytes: 1, when_deleted: "forget" })
  end

  def read(keys, stamp: "1", size: MEGABYTE / 4)
    reader = Heavy.new(keys, size, stamp)
    [ @source.add_reading({}).take(reader.list, reader:).refresh, reader.asked ]
  end

  def counts(reading) = reading.values.values_at(:added, :changed, :left_over, :failed, :gone, :skipped)

  test "a budget is spent by text or by time, and by the first document at the earliest" do
    now    = 0
    budget = Reading::Budget.new(minutes: 1, megabytes: 1, clock: -> { now })
    refute_predicate budget, :spent?
    budget.fetch { Htmseek::Document.new(title: "Ä", text: "ä" * (MEGABYTE / 2)) }
    assert_predicate budget, :spent?

    budget = Reading::Budget.new(minutes: 1, megabytes: 1, clock: -> { now })
    now = 60
    assert_predicate budget, :spent?
  end

  test "a source of three budgets arrives in three readings, and nothing of it is a problem or gone" do
    keys = (1..12).map { format("k%02d", it) }
    came = Array.new(4) { read(keys) }

    assert_equal [ [ 4, 0, 8, 0, 0, 0 ], [ 4, 0, 4, 0, 0, 0 ], [ 4, 0, 0, 0, 0, 0 ], [ 0, 0, 0, 0, 0, 0 ] ], came.map { counts(it.first) }
    assert_equal [ [ 12, nil, false ] ], came.map { |reading, _| [ reading.found, reading.error, reading.held ] }.uniq
    assert_equal [ *keys.each_slice(4), [] ], came.map(&:last)
  end

  test "changed ones wait in the same way, and those that have no stamp take turns" do
    keys = (1..6).map { "k#{it}" }
    2.times { read(keys) }
    assert_equal [ [ 0, 4, 2, 0, 0, 0 ], [ 0, 2, 0, 0, 0, 0 ] ], Array.new(2) { counts(read(keys, stamp: "2").first) }

    @source.listings_dataset.update(asked_at: nil)
    assert_equal keys, Array.new(2) { |turn| travel((turn + 1).minutes) { read(keys, stamp: nil).last } }.flatten.uniq.sort
  end

  test "a document that is larger than the budget is read all the same, and new ones do not wait for all changed ones" do
    read(%w[a b])
    reading, asked = read(%w[a b c], stamp: "2", size: 2 * MEGABYTE)
    assert_equal [ 1, 2 ], [ asked.size, reading.left_over ]
    @source.update(own_settings: { reading_megabytes: 4 })
    assert_includes read(%w[a b c], stamp: "3", size: 2 * MEGABYTE).last, "c"
  end
end
