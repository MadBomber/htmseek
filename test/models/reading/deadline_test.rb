require "test_helper"
require "support/queue_rows"
require "support/scripted_source"

# Readings that wait long, and readings that hang
class ReadingDeadlineTest < ActiveSupport::TestCase
  include QueueRows
  include ScriptedSource
  include ActiveJob::TestHelper

  setup do
    @source = make_source("one", next_read_at: 1.day.from_now)
  end

  def job(reading) = ReadSourceJob.new(reading.source.collection_id, reading.id)

  # @return [Reading] that somebody began so long ago
  def begun(ago, source: @source) = source.add_reading({}).tap { |reading| reading.start && reading.update(started_at: ago.ago) }

  test "a third source that waits two hours behind two long readings is read all the same" do
    long    = %w[two three].map { begun(119.minutes, source: make_source(it)) }
    waiting = @source.add_reading(created_at: 2.hours.ago)
    in_queue(job(waiting))
    TickJob.perform_now

    assert_equal %w[running running queued], [ *long, waiting ].map { it.refresh.state }
    assert waiting.start
  end

  test "one whose job failed, was deleted or never came is given up" do
    lost, failed, done = Array.new(3) { make_source("s#{it}").add_reading(created_at: 2.hours.ago) }
    failed_job(job(failed))
    in_queue(job(done)).update!(finished_at: Time.current)
    TickJob.perform_now

    assert_equal %w[failed] * 3, [ lost, failed, done ].map { it.refresh.state }
  end

  test "a reading has three times its minutes, and is over then with a plain reason" do
    @source.update(own_settings: { reading_minutes: 10 })
    fresh, late = begun(29.minutes), begun(31.minutes, source: make_source("two").tap { it.update(own_settings: { reading_minutes: 10 }) })
    TickJob.perform_now

    assert_equal %w[running failed], [ fresh, late ].map { it.refresh.state }
    assert_match(/did not answer for 30 minutes/, late.error)
    assert late.source.add_reading({}).start, "the source is free again"
  end

  test "while its worker still hangs, no other worker is sent after it" do
    late = begun(4.hours)
    running(job(late))
    TickJob.perform_now
    assert_no_enqueued_jobs(only: ReadSourceJob) do
      second = @source.refresh.check(trigger: "manual")
      assert_equal "failed", second.refresh.state
      assert_match(/still hangs.*restart/i, second.error)
    end
    assert_equal [ late.id ], Reading::Hanging.all.map(&:id)

    SolidQueue::ClaimedExecution.delete_all
    SolidQueue::Job.update_all(finished_at: Time.current)
    assert_enqueued_jobs(1, only: ReadSourceJob) { @source.refresh.check(trigger: "manual") }
  end

  test "a document that never comes fails by itself, and the rest waits for the next reading" do
    reader = Object.new
    reader.define_singleton_method(:fetch) { |entry| entry.key == "b" ? sleep : Htmseek::Document.new(title: entry.key, text: "Text.") }
    entries = %w[a b c].map { Htmseek::Entry.new(key: it, stamp: "1") }
    @source.define_singleton_method(:budget) { Reading::Budget.new(minutes: 0.005, megabytes: 1) }
    reading = @source.add_reading({}).tap { it.associations[:source] = @source }
    Timeout.timeout(20) { reading.take(Htmseek::Listing.new(entries:, complete: true), reader:) }

    assert_equal [ "finished", 1, 1, 1 ], [ reading.state, reading.added, reading.failed, reading.left_over ]
    assert_match(/b: .*did not answer/, reading.error)
  end

  test "a listing that never comes ends the reading, though the source rescues everything" do
    stubborn = Object.new
    stubborn.define_singleton_method(:list) do
      sleep
    rescue StandardError
      retry
    end
    reading = @source.add_reading({})
    short   = Reading::Budget.new(minutes: 0.005, megabytes: 1)
    Timeout.timeout(20) do
      Reading::Budget.stub(:new, short) { Htmseek::Shelf::Catalogue.stub(:new, stubborn) { ReadSourceJob.perform_now(@source.collection_id, reading.id) } }
    end

    assert_equal "failed", reading.refresh.state
    assert_match(/did not say within .* what it has/, reading.error)
  end

  test "a time-out of the source's own is a matter of that document" do
    reading = scripted({ slow: Net::ReadTimeout.new, text: "Text." })
    assert_equal [ 1, 1 ], [ reading.added, reading.failed ]
  end

  test "a job that comes back after its reading was given up writes nothing" do
    reading = begun(4.hours)
    reader  = Object.new
    reader.define_singleton_method(:fetch) do |entry|
      Reading.release_overdue
      Htmseek::Document.new(title: entry.key, text: "Too late.")
    end
    reading.take(Htmseek::Listing.new(entries: [ Htmseek::Entry.new(key: "a") ], complete: true), reader:)

    assert_equal [ "failed", 0 ], [ reading.refresh.state, @source.candidates.count ]
  end

  test "one that is given up while it stores what it fetched stays given up" do
    reading = begun(4.hours)
    whole   = Reading::Taking.instance_method(:call)
    Reading::Taking.define_method(:call) { Reading.release_overdue && whole.bind_call(self) }
    entry = Htmseek::Entry.new(key: "a", document: Htmseek::Document.new(title: "A", text: "Too late."))
    reading.take(Htmseek::Listing.new(entries: [ entry ], complete: true), reader: nil)

    assert_equal [ "failed", 1 ], [ reading.refresh.state, @source.refresh.failures ]
    assert_match(/did not answer/, reading.error)
    assert_nil @source.last_read_at
  ensure
    Reading::Taking.define_method(:call, whole)
  end

  test "a source that says late that it is down does not count as having failed twice" do
    reading = begun(4.hours)
    Reading.release_overdue
    after = @source.refresh.next_read_at
    reading.fail_with("The shelf cannot be reached")
    reading.break_off("Interrupted by a restart")

    assert_equal [ 1, after ], @source.refresh.values.values_at(:failures, :next_read_at)
    assert_match(/did not answer/, reading.refresh.error)
  end

  test "what a source is read with is noted before it is asked" do
    before = @source.looks_for
    reading = @source.add_reading({}).tap(&:start)
    Source[@source.id].update(where: "two")
    reading.take(Htmseek::Listing.new(entries: [], complete: true), reader: nil)
    assert_equal before, reading.refresh.read_with
  end
end
