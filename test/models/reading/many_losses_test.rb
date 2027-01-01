require "test_helper"
require "support/scripted_source"
require "support/queue_rows"

# Thousands of documents that are lost at once: the memory is not kept from everybody else meanwhile, and
# a person who says that they are gone does not wait for it
class ReadingManyLossesTest < ActiveSupport::TestCase
  include ScriptedSource
  include QueueRows
  include ActiveJob::TestHelper

  setup do
    @source = make_source("one")
    @source.update(limit: 200, own_settings: { when_deleted: "forget" })
  end

  # @return [Integer] how often the memory was taken for one's own while the block went on
  def memory_taken
    taken = 0
    lock  = HTM::NodeMerge.method(:lock)
    HTM::NodeMerge.stub(:lock, -> { (taken += 1) && lock.call }) { yield }
    taken
  end

  # @return [Reading] that asks about all twelve
  def held
    scripted(keys(1..12))
    scripted([]).tap { assert_predicate it, :undecided? }
  end

  test "what is lost is lost a part at a time, and the memory is free in between" do
    scripted(keys(1..12))
    listings = @source.listings_dataset
    whole    = memory_taken { assert_equal 6, Reading::Losses.new(@source).call(listings.limit(6).select_map(:document_id)) }
    parts    = memory_taken { assert_equal 6, Reading::Losses.new(@source, slice: 2).call(listings.where(gone_at: nil).select_map(:document_id)) }

    assert_equal whole + 2, parts, "three parts and not one"
    assert_equal keys(1..12), forgotten
  end

  test "each part is told, so that a reading counts as it goes" do
    scripted(keys(1..5))
    told = []
    Reading::Losses.new(@source, slice: 2).call(@source.listings_dataset.select_map(:document_id)) { told << it }

    assert_equal [ 2, 2, 1 ], told
  end

  test "somebody who says that they are gone has the answer at once, and a job forgets them" do
    reading = held
    taken   = memory_taken { assert_equal 12, reading.confirm_later(by: "ann@example.org") }

    assert_equal [ 0, "gone", 0, [] ], [ taken, reading.refresh.decision, reading.gone, forgotten ]
    assert_nil question, "nobody is asked a second time"
    assert_enqueued_with job: ForgetLossesJob, args: [ @source.collection_id, reading.id ], queue: "readings"

    perform_enqueued_jobs(only: ForgetLossesJob)
    assert_equal [ 12, keys(1..12) ], [ reading.refresh.gone, forgotten ]
  end

  test "the job can be done again, and one that broke off goes on where it was" do
    reading = held
    reading.confirm_later(by: "ann@example.org")
    Reading::Losses.new(@source).call(@source.listings_dataset.limit(4).select_map(:document_id)) # as far as it came
    2.times { ForgetLossesJob.perform_now(@source.collection_id, reading.id) }

    assert_equal [ 8, keys(1..12) ], [ reading.refresh.gone, forgotten ]
  end

  test "the tick sends for a job the queue did not take, until the work is done" do
    reading = held
    refused = ->(*) { raise SolidQueue::Job::EnqueueError, "queue unavailable" }
    ForgetLossesJob.stub(:perform_later, refused) { assert_equal 12, reading.confirm_later(by: "ann@example.org") }
    in_queue(ReadSourceJob.new(@source.collection_id, reading.id))
    TickJob.perform_now
    assert_enqueued_with job: ForgetLossesJob, args: [ @source.collection_id, reading.id ], queue: "readings"
    perform_enqueued_jobs(only: ForgetLossesJob)
    assert_equal keys(1..12), forgotten
    assert_no_enqueued_jobs(only: ForgetLossesJob) { TickJob.perform_now }
  end

  test "an earlier decision about an incomplete listing does not take what goes missing later" do
    scripted(keys(1..24))
    first = scripted(keys(1..12).index_with(GONE), stamp: "2", complete: false)
    assert_equal 12, first.confirm(by: "ann@example.org")
    later = scripted(keys(13..24).index_with(GONE), stamp: "2", complete: false)
    assert_predicate later, :undecided?

    assert_empty first.missing
    assert_no_enqueued_jobs(only: ForgetLossesJob) { TickJob.perform_now }
    assert_equal keys(1..12), forgotten
  end

  test "the tick leaves a waiting job alone, but sends again for a failed one" do
    reading = held
    reading.confirm_later(by: "ann@example.org")
    clear_enqueued_jobs
    job = in_queue(ForgetLossesJob.new(@source.collection_id, reading.id))
    assert_no_enqueued_jobs(only: ForgetLossesJob) { TickJob.perform_now }
    job.failed_with(RuntimeError.new("interrupted"))
    Reading::Losses.new(@source).call(@source.listings_dataset.limit(4).select_map(:document_id))
    assert_equal 8, @source.losses_left
    assert_no_enqueued_jobs(only: ForgetLossesJob) { TickJob.perform_now }
    travel 61.seconds
    assert_enqueued_jobs(1, only: ForgetLossesJob) { TickJob.perform_now }
    perform_enqueued_jobs(only: ForgetLossesJob)
    assert_equal [ 8, keys(1..12) ], [ reading.refresh.gone, forgotten ]
  end

  test "a job that fails every time is tried ever more rarely" do
    reading = held
    reading.confirm_later(by: "ann@example.org")
    clear_enqueued_jobs
    3.times { failed_job(ForgetLossesJob.new(@source.collection_id, reading.id)) }
    now = Time.current
    assert_no_enqueued_jobs(only: ForgetLossesJob) { Reading.resume_losses(now + 3.minutes) }
    assert_enqueued_jobs(1, only: ForgetLossesJob) { Reading.resume_losses(now + 5.minutes) }
  end

  test "the next try comes after a minute, then twice as long after each failure, up to a day" do
    at     = Time.utc(2026, 12, 31, 12)
    pauses = [ 1, 2, 3, 11, 12, 40 ].map { |count| (Reading.next_try([ at ] * count) - at) / 60 }
    assert_equal [ 1, 2, 4, 1024, 1440, 1440 ], pauses
    assert_operator Reading.next_try([]), :<, at
    assert_equal at + 2.minutes, Reading.next_try([ at, at - 1.hour ]), "counted from the last one"
  end

  test "successive ticks give an interrupted reading only one new job" do
    reading = held
    ForgetLossesJob.stub(:perform_later, false) { reading.confirm_later(by: "ann@example.org") }
    args = [ @source.collection_id, reading.id ]
    in_queue(ForgetLossesJob.new(*args)).update!(finished_at: Time.current)
    queued = ->(*given) { in_queue(ForgetLossesJob.new(*given)) }
    ForgetLossesJob.stub(:perform_later, queued) { 2.times { TickJob.perform_now } }
    jobs = SolidQueue::Job.where(class_name: ForgetLossesJob.name, finished_at: nil)
    assert_equal [ args ], jobs.map { it.arguments["arguments"] }
  end

  test "a job at work needs no second one, and what came back no longer counts" do
    reading = held
    reading.confirm_later(by: "ann@example.org")
    clear_enqueued_jobs
    running(ForgetLossesJob.new(@source.collection_id, reading.id))
    scripted(keys(1..3), complete: false)
    assert_equal 9, @source.losses_left
    assert_no_enqueued_jobs(only: ForgetLossesJob) { TickJob.perform_now }
  end

  test "what a complete and a partial listing both missed counts once" do
    held.confirm_later(by: "ann@example.org")
    second = scripted(keys(1..10).index_with(GONE), stamp: "2", complete: false)
    assert_equal 10, second.confirm_later(by: "ann@example.org")
    assert_equal 12, @source.losses_left
  end

  test "nothing is forgotten for a reading that nobody decided about, or that was decided otherwise" do
    reading = held
    ForgetLossesJob.perform_now(@source.collection_id, reading.id)
    assert_empty forgotten

    reading.dismiss(by: "ann@example.org")
    assert_nil reading.confirm_later(by: "bob@example.org")
    assert_no_enqueued_jobs(only: ForgetLossesJob)
    ForgetLossesJob.perform_now(@source.collection_id, reading.id)
    assert_empty forgotten
  end

  test "what came back before the job ran is not forgotten" do
    reading = held
    reading.confirm_later(by: "ann@example.org")
    scripted(keys(1..3), complete: false)
    perform_enqueued_jobs(only: ForgetLossesJob)

    assert_equal [ 9, keys(4..12) ], [ reading.refresh.gone, forgotten ]
  end

  test "a source that was removed meanwhile is no matter of the job" do
    reading = held
    reading.confirm_later(by: "ann@example.org")
    Source[@source.id].remove

    assert_nothing_raised { perform_enqueued_jobs(only: ForgetLossesJob) }
  end

  # ── what happens while the job is at work: it takes minutes for thousands ──

  # Does the job of a reading that asks about 12, of which 10 are one part, and calls the block after the first part
  #
  # @return [Reading]
  def between_two_parts(&meanwhile)
    reading = held
    reading.confirm_later(by: "ann@example.org")
    whole = Reading::Losses.instance_method(:lose)
    parts = 0
    Reading::Losses.define_method(:lose) { |*given| whole.bind_call(self, *given).tap { meanwhile.call(reading) if (parts += 1) == 1 } }
    perform_enqueued_jobs(only: ForgetLossesJob)
    Reading.where(id: reading.id).first
  ensure
    Reading::Losses.define_method(:lose, whole)
    Reading::Losses.send(:private, :lose)
  end

  test "documents that a reading finds again between two parts are not forgotten" do
    reading = between_two_parts { scripted(keys(1..12), complete: false) }

    assert_equal [ 10, [], 12 ], [ reading.gone, forgotten, there.size ], "the first part is back as well, as the source has it again"
  end

  test "nor is anything more, once somebody says of a later reading that they are not gone" do
    reading = between_two_parts do
      later = scripted([])
      assert_predicate later, :undecided?, "the two that are left are all it should have"
      assert later.dismiss(by: "bob@example.org")
    end

    assert_equal [ 10, 10 ], [ reading.gone, forgotten.size ]
    assert_equal 0, @source.losses_left
    assert_no_enqueued_jobs(only: ForgetLossesJob) { TickJob.perform_now }
  end

  test "a source that is removed between two parts ends the job, and that is no failure" do
    reading = nil
    assert_nothing_raised { reading = between_two_parts { Source[@source.id].remove } }
    assert_nil reading
  end

  test "the slower of two who say that they are gone is told nothing of the kind" do
    reading = held
    assert_equal 12, reading.confirm_later(by: "ann@example.org")
    assert_nil Reading[reading.id].confirm_later(by: "bob@example.org")
    assert_enqueued_jobs 1, only: ForgetLossesJob
  end
end
