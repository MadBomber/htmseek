require "test_helper"

# How often sources may be read, and are
class SourceIntervalsTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  Intervals = Source::Intervals

  # The shelf, as a kind of source that says so of itself
  def shelf(**about, &) = Htmseek::Shelf::Source.stub(:about, Htmseek::Shelf::Source.about.with(**about), &)

  def about(**) = Htmseek::Shelf::Source.about.with(**)

  def attach(kind: "shelf", **) = Source.new(collection_id: (@collection ||= make_collection).id, kind:, name: "Main", where: "main", **)

  test "every interval has a name" do
    names = { 1 => "every minute", 5 => "every 5 minutes", 60 => "every hour", 90 => "every 90 minutes", 360 => "every 6 hours",
              1440 => "every day", 4320 => "every 3 days", 10_080 => "every week", 20_160 => "every 2 weeks" }
    names.each { |minutes, name| assert_equal name, Intervals.name_of(minutes) }
  end

  test "a kind may be read as often as it says, five minutes at the least, and six hours unless it says more" do
    assert_equal [ 5, 5, 20, 360, 5 ], [ about(shortest: 1/12r), about(shortest: 0.001), about(shortest: 1/3r), about, nil ].map { Intervals.new(it).least }
    assert_equal "every 6 hours", Intervals.new(about).choices.keys.first
    assert_equal 10, Intervals.new(about(shortest: 1/12r)).choices.size
  end

  test "a new source begins with what its kind says, the longer of every and shortest" do
    assert_equal [ 360, 1440, 15, 480 ], [ about(every: 1), about(every: 24), about(every: 1/4r, shortest: 1/12r), about(every: 8) ].map { Intervals.new(it).default }
    assert_equal "every 8 hours", Intervals.new(about(every: 8)).choices.key(480), "it can be chosen, though it is not a usual one"
    shelf(shortest: 1/12r, every: 1/12r) { assert_equal 5, attach.save.every_minutes }
    assert_equal 1440, attach(kind: "catalogue", name: "Cards").save.every_minutes
  end

  test "one kind may be read every five minutes, another may not" do
    shelf(shortest: 1/12r) { assert_predicate attach(every_minutes: 5), :valid? }
    refused = attach(kind: "catalogue", every_minutes: 5)

    assert_equal [ "How often it is read is not one of the choices" ], refused.tap(&:valid?).errors.full_messages
    assert_not_predicate attach(every_minutes: 7), :valid?
  end

  test "hours can still be given and read, and an earlier version finds whole ones" do
    shelf(shortest: 1/12r) do
      source = attach(every_hours: 1/4r).save

      assert_equal [ 15, 1/4r, 1 ], [ source.every_minutes, source.every_hours, source.refresh[:every_hours] ]
      assert_equal [ 1440, 24, 24 ], source.update(every_hours: "24").then { [ it.every_minutes, it.every_hours, it[:every_hours] ] }
    end
  end

  test "when a kind says later that it may not be read so often, its sources are not, and can still be changed" do
    source = shelf(shortest: 1/12r) { attach(every_minutes: 5).save }

    assert_equal [ 360, "every 6 hours" ], [ source.interval, source.interval_name ]
    freeze_time { source.check && assert_equal(6.hours.from_now, source.next_read_at) }
    assert_predicate source.set(every_minutes: 360, name: "Other"), :valid?
  end

  test "a source that is read every five minutes is not read twice at a time, and rests when a reading was long" do
    shelf(shortest: 1/12r) do
      source = attach(every_minutes: 5).save
      travel_to(Time.utc(2027, 1, 1, 12))
      reading = source.check
      reading.start
      travel(6.minutes)
      assert_no_enqueued_jobs(only: ReadSourceJob) { TickJob.perform_now }
      assert_equal 1, source.readings_dataset.count

      travel(6.minutes)
      reading.take(Htmseek::Listing.new(entries: [], complete: true))
      assert_equal 5.minutes.from_now, source.refresh.next_read_at
      assert_no_enqueued_jobs(only: ReadSourceJob) { TickJob.perform_now }
      travel(5.minutes)
      assert_enqueued_jobs(1, only: ReadSourceJob) { TickJob.perform_now }
    end
  end

  test "a reading that failed after its time does not begin again at once, and one in time changes nothing" do
    source = attach(every_minutes: 360).save
    freeze_time do
      source.check.fail_with("no")
      assert_equal 6.hours.from_now, source.refresh.next_read_at
      source.update(next_read_at: 1.minute.ago)
      source.add_reading({}).fail_with("no")
      assert_equal 12.hours.from_now, source.refresh.next_read_at
    end
  end

  test "readings that found nothing new go after a day, but for the last one" do
    source = attach.save
    other  = attach(name: "Other", where: "other").save
    over   = ->(ago, state: "finished", of: source, **counts) { of.add_reading(state:, finished_at: ago.ago, **counts).id }
    kept   = [ over.(3.days, added: 1), over.(3.days, changed: 1), over.(3.days, gone: 1), over.(3.days, failed: 1), over.(3.days, held: true, decision: "kept"),
               over.(3.days, of: other) ]
    over.(3.days, state: "failed")
    300.times { over.(2.days, skipped: 4) }
    kept << over.(2.hours)
    source.add_reading({}).take(Htmseek::Listing.new(entries: [], complete: true))

    assert_equal kept, Reading.where(source_id: [ source.id, other.id ]).order(:id).select_map(:id)[...-1]
    travel(3.days) do
      source.readings_dataset.clear_quiet
      assert_equal "finished", source.last_reading.state
    end
  end
end
