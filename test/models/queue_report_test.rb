require "test_helper"

# What QueueReport does today, for the pages of the sources
class QueueReportTest < ActiveSupport::TestCase
  setup { @source = make_source }

  def report
    QueueReport.new(@collection)
  end

  def document(key, **) = make_document(key, **)

  # An imported document that took +seconds+, finished +ago+
  def imported(pmid, seconds, ago: 1.hour)
    done = ago.ago
    document(pmid, state: "imported", started_at: done - seconds, imported_at: done)
  end

  # ── counts ──

  test "every state is counted, those without a document as 0" do
    assert_equal({ "waiting" => 0, "importing" => 0, "imported" => 0, "failed" => 0 }, report.counts)

    document 1
    document 2
    document 3, state: "failed"

    assert_equal({ "waiting" => 2, "importing" => 0, "imported" => 0, "failed" => 1 }, report.counts)
  end

  test "a document of no source is counted, though it can not be imported" do
    document 1, source: nil, collection: @collection

    assert_equal 1, report.counts["waiting"]
    assert_equal 0, report.importable
  end

  # ── what is at work, and what waits ──

  test "working_on is the document being imported, or nil" do
    assert_nil report.working_on

    at_work = document(1, state: "importing")
    document(2, state: "importing")

    assert_equal at_work, report.working_on
  end

  test "importable leaves out what waits only for paused feeds, and counts a document of two sources once" do
    paused = make_source("paused", paused: true)
    other  = make_source("other")
    document 1, source: paused
    shared = document(2)
    Listing.note(other.id, { shared.id => nil })

    assert_equal 1, report.importable
    assert_equal 2, report.counts["waiting"]
  end

  test "reading counts the readings that are queued or running" do
    %w[queued running finished failed].each { @source.add_reading(state: it) }

    assert_equal 2, report.reading
  end

  test "state is the queue's one row, made if there is none" do
    assert_difference("ImportQueue.count", 1) { assert_equal ImportQueue.current, report.state }
  end

  test "what has been asked once stays as it was" do
    once = report
    assert_equal [ 0, 0, 0 ], [ once.counts["waiting"], once.importable, once.reading ]

    document 1
    @source.add_reading({})

    assert_equal [ 0, 0, 0 ], [ once.counts["waiting"], once.importable, once.reading ]
  end

  # ── busy? ──

  test "not busy when nothing is at work, read or waiting" do
    refute_predicate report, :busy?
  end

  test "busy with a document at work, also while the queue is held" do
    document 1, state: "importing"
    ImportQueue.hold("gone")

    assert_predicate report, :busy?
  end

  test "busy while a source is read" do
    @source.add_reading({})

    assert_predicate report, :busy?
  end

  test "busy while documents wait, unless the queue is held" do
    document 1
    assert_predicate report, :busy?

    ImportQueue.hold("gone")
    refute_predicate report, :busy?

    travel 6.minutes
    assert_predicate report, :busy?
  end

  test "documents of a paused source do not make it busy" do
    @source.pause
    document 1

    refute_predicate report, :busy?
  end

  # ── running? ──

  def process(beat)
    SolidQueue::Process.create!(kind: "Worker", name: "worker-#{beat.to_i}-#{SecureRandom.hex(2)}", pid: 1, last_heartbeat_at: beat)
  end

  test "not running without a process" do
    refute_predicate report, :running?
  end

  test "running while a process has been heard from in the last five minutes" do
    process(6.minutes.ago)
    refute_predicate report, :running?

    process(4.minutes.ago)
    assert_predicate report, :running?
  end

  # ── pace and left ──

  test "without an imported document that says when it began there is no pace, and no time left" do
    document 1
    document 2, state: "imported", imported_at: Time.current # adopted: never started

    assert_nil report.pace
    assert_nil report.left
  end

  test "the pace is the median of the times" do
    [ 90, 30, 60 ].each_with_index { |seconds, i| imported(i, seconds) }

    assert_in_delta 60, report.pace, 0.001
  end

  test "of an even number of times the pace is the higher of the middle two" do
    [ 10, 20, 30, 40 ].each_with_index { |seconds, i| imported(i, seconds) }

    assert_in_delta 30, report.pace, 0.001
  end

  test "only the last twenty imports are measured" do
    20.times { imported(it, 50, ago: (it + 1).minutes) }
    25.times { imported(100 + it, 500, ago: 1.day + it.minutes) }

    assert_in_delta 50, report.pace, 0.001
  end

  test "a document tried again keeps its start, and is measured once it is imported" do
    imported(1, 10)
    document 2, state: "failed", started_at: 1.hour.ago

    assert_in_delta 10, report.pace, 0.001
  end

  test "what is left is the pace for each document that can be imported" do
    imported(1, 40)
    document 2
    document 3
    document 4, source: nil, collection: @collection

    assert_in_delta 80, report.left, 0.001
  end

  test "nothing that waits, no time left" do
    imported(1, 40)

    assert_nil report.left
  end
end
