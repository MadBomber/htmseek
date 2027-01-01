require "test_helper"
require "support/shelves"
require "support/queue_rows"
require "support/scripted_source"

# What the pages say of sources that fail, hang or lose documents
class SourcesTroubleTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper
  include Shelves
  include QueueRows
  include ScriptedSource

  setup do
    sign_in
    @collection = make_collection("Sleep")
    @source     = attach_shelf(when_deleted: "forget")
  end

  def show = get(collection_source_path(@collection, @source))

  test "a source that fails again and again says why, and when it is tried next" do
    @source.add_reading({}).fail_with("The shelf is locked")
    show
    assert_select "#failing", 0
    2.times { @source.add_reading({}).fail_with("The shelf is locked") }
    show
    assert_select "#failing", /could not be read 3 times in a row.*The shelf is locked.*The next try is in 1 day/m

    post collection_source_readings_path(@collection, @source)
    show
    assert_select "#failing", 0
  end

  test "how long the pause becomes is said with the interval of the source" do
    2.times { @source.add_reading({}).fail_with("The shelf is locked") }
    { 24 * 60 => "a day", 3 * 24 * 60 => "3 days", 7 * 24 * 60 => "a week", 6 * 60 => "a day" }.each do |minutes, words|
      @source.update(every_minutes: minutes)
      show
      assert_select "#failing", /up to #{words}, or longer/
    end
  end

  test "documents that were forgotten without a question are told" do
    put(ferns: "Shade.", hostas: "Slugs.", moss: "Damp.", compost: "Warm.")
    read
    %w[hostas moss compost].each { books.delete(it) }
    read
    show
    assert_select "#lost", /3 documents were forgotten because they are gone at the source/

    travel(4.days) { show and assert_select("#lost", 0) }
  end

  test "a worker that hangs is told on the page of the jobs" do
    get jobs_path
    assert_select "#hanging", 0
    reading = @source.add_reading({}).tap(&:start)
    reading.update(started_at: 1.day.ago)
    running(ReadSourceJob.new(@collection.id, reading.id))
    Reading.release_overdue

    get jobs_path
    assert_select "#hanging", /1 worker hangs.*Shelf main.*start them again/m
  end

  test "asking again for what was not taken leaves what said that it is gone, and with it a question" do
    @source = make_source("one", collection: @collection).tap { it.update(limit: 200) }
    scripted(keys(1..12))
    held = scripted({ **keys(1..4).index_with { "New." }, **keys(5..12).index_with(GONE), scan: SKIP }, stamp: "2", complete: false)
    assert_equal [ true, 8 ], [ held.held?, held.missing.count ]
    delete collection_source_refusals_path(@collection, @source)

    assert_equal [ 8, %w[gone] ], [ held.missing.count, @source.refusals_dataset.distinct.select_map(:what) ]
    assert_equal held.id, question&.id
  end
end
