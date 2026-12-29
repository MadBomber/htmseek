require "test_helper"
require "support/scripted_source"

# Thousands of documents that are lost at once: the memory is not kept from everybody else meanwhile, and
# a person who says that they are gone does not wait for it
class ReadingManyLossesTest < ActiveSupport::TestCase
  include ScriptedSource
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

  test "nothing is forgotten for a reading that nobody decided about, or that was decided otherwise" do
    reading = held
    ForgetLossesJob.perform_now(@source.collection_id, reading.id)
    assert_empty forgotten

    reading.dismiss(by: "ann@example.org")
    assert_equal 0, reading.confirm_later(by: "bob@example.org")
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
end
