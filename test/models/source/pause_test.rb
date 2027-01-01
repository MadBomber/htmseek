require "test_helper"

# A source that fails again and again is asked ever more rarely, and says so
class SourcePauseTest < ActiveSupport::TestCase
  # A kind that may be read every five minutes
  def run = Htmseek::Shelf::Catalogue.stub(:about, Htmseek::Shelf::Catalogue.about.with(shortest: 1/12r)) { super }

  setup { @source = make_source(next_read_at: 1.minute.ago).tap { it.update(every_minutes: 5) } }

  def fail_once = @source.add_reading({}).tap(&:start).fail_with("It is down")

  def finish = @source.add_reading({}).tap(&:start).take(Htmseek::Listing.new(entries: [], complete: true), reader: nil)

  def pause = ((@source.refresh.next_read_at - Time.current) / 60).round

  test "every failure in a row doubles the time to the next reading, up to a day" do
    freeze_time do
      assert_equal [ 5, 10, 20, 40, 80, 160, 320, 640, 1280, 1440, 1440 ], Array.new(11) { fail_once and pause }
    end
  end

  test "one that is read once a week is not read later than that" do
    @source.update(every_minutes: 7 * 24 * 60)
    freeze_time { assert_equal [ 7 * 24 * 60 ] * 3, Array.new(3) { fail_once and pause } }
  end

  test "a reading that comes to an end ends it, and so does another place" do
    freeze_time do
      4.times { fail_once }
      finish
      fail_once
      assert_equal 5, pause
      4.times { fail_once }
      @source.refresh.update(where: "other")
      assert_operator @source.refresh.next_read_at, :<=, Time.current
    end
  end

  test "a day of failures is a dozen readings, not 288" do
    travel_to Time.utc(2027, 1, 1)
    start = Time.current
    count = 0
    while Time.current < start + 1.day
      fail_once
      count += 1
      travel_to @source.refresh.next_read_at
    end
    assert_operator count, :<=, 12
  end

  test "what the source asks for puts the next reading off, also one without a time, and never brings it nearer" do
    freeze_time do
      @source.leave_alone(2.hours.from_now)
      assert_equal 120, pause
      @source.leave_alone(1.hour.from_now)
      assert_equal 120, pause
      @source.add_reading({}).tap(&:start).fail_with("Too many requests", wait: 3.days.to_i)
      assert_equal 3 * 24 * 60, pause
    end
  end

  test "what is no fault of the source makes no pause" do
    freeze_time do
      3.times { fail_once }
      @source.add_reading(state: "running")
      Reading.release_interrupted
      assert_equal 3, @source.refresh.failures
    end
  end

  test "somebody who reads it now begins anew" do
    freeze_time do
      5.times { fail_once }
      @source.refresh.check(trigger: "manual").fail_with("It is down")
      assert_equal [ 1, 5 ], [ @source.refresh.failures, pause ]
    end
  end

  test "failed readings go after a day, but for the last one" do
    3.times { fail_once }
    travel(2.days) { assert_equal 1, fail_once.then { @source.readings_dataset.count } }
  end

  test "code of the version before can still add one" do
    row = @source.values.slice(:collection_id, :kind, :every_hours).merge(name: "Old", where: "old")
    id  = HTM.db[:htmseek_sources].insert(row)
    assert_equal 1440, Source[id].every_minutes
  end
end
