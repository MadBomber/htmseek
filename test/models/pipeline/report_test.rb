require "test_helper"

# What goes on in a collection, for the pages of its sources
class PipelineReportTest < ActiveSupport::TestCase
  setup { @source = make_source }

  def report = Pipeline::Report.new(@collection)

  # @param ago [Array<ActiveSupport::Duration>] when a document was done
  def done(*ago) = ago.each_with_index { |time, at| make_document("done#{at}", now: :stored).update(imported_at: time.ago) }

  test "under way is what waits, but for what only paused sources have" do
    make_document 1, source: make_source("paused", paused: true)
    shared = make_document(2)
    Listing.note(make_source("other").id, { shared.id => nil })
    make_document 3, now: :storing

    assert_equal [ 3, 1, 2 ], report.then { [ it.counts["waiting"], it.importable, it.under_way ] }
  end

  test "reading counts the readings that are queued or running" do
    %w[queued running finished failed].each { @source.add_reading(state: it) }
    assert_equal 2, report.reading
  end

  test "busy while something is read, or waits and the queue is not held" do
    assert_not_predicate report, :busy?
    make_document 1
    assert_predicate report, :busy?
    ImportQueue.hold("gone")
    assert_not_predicate report, :busy?
    travel(6.minutes) { assert_predicate report, :busy? }
    @source.add_reading({})
    assert_predicate report, :busy?
  end

  test "documents of a paused source do not make it busy" do
    @source.pause
    make_document 1
    assert_not_predicate report, :busy?
  end

  def process(beat, queues: "*") = SolidQueue::Process.create!(kind: "Worker", name: "worker-#{SecureRandom.hex(4)}", pid: 1, last_heartbeat_at: beat, metadata: { queues: })

  test "a queue that no worker takes is named" do
    assert_equal %w[import htm readings feeds solid_queue_recurring], report.unserved
    process(1.minute.ago, queues: "import")
    process(1.minute.ago, queues: "feeds,readings,default")
    process(6.minutes.ago, queues: "htm")
    assert_equal %w[htm solid_queue_recurring], report.unserved
    process(1.minute.ago, queues: "solid*")
    assert_equal %w[htm], report.unserved
    process(1.minute.ago)
    assert_empty report.unserved
  end

  test "running while a process has been heard from in the last five minutes" do
    process(6.minutes.ago)
    assert_not_predicate report, :running?
    process(4.minutes.ago)
    assert_predicate report, :running?
  end

  test "the pace is the median time from one document to the next, so that a night between does not count" do
    freeze_time { done(1.day, 60.seconds, 40.seconds, 10.seconds) && assert_in_delta(30, report.pace, 0.001) }
    make_document 1
    make_document 2
    assert_in_delta 60, report.left, 0.001
  end

  test "without two documents that are done there is no pace, and with nothing to do no time left" do
    make_document 1
    done(1.minute)
    assert_equal [ nil, nil ], [ report.pace, report.left ]
  end
end
