require "test_helper"

# What QueueReport does today, for the Feeds pages
class QueueReportTest < ActiveSupport::TestCase
  setup { @feed = make_feed }

  def report
    QueueReport.new
  end

  def article(pmid, state: "waiting", feed: @feed, **attributes)
    Article.create!(pmid: pmid.to_s, title: "Article #{pmid}", content: "About #{pmid}.", state: state, **attributes).tap do |one|
      feed&.feed_articles&.create!(article: one)
    end
  end

  # An imported article that took +seconds+, finished +ago+
  def imported(pmid, seconds, ago: 1.hour)
    done = ago.ago
    article(pmid, state: "imported", started_at: done - seconds, imported_at: done)
  end

  # ── counts ──

  test "every state is counted, those without an article as 0" do
    assert_equal({ "waiting" => 0, "importing" => 0, "imported" => 0, "failed" => 0 }, report.counts)

    article 1
    article 2
    article 3, state: "failed"

    assert_equal({ "waiting" => 2, "importing" => 0, "imported" => 0, "failed" => 1 }, report.counts)
  end

  test "an article of no feed is counted, though it can not be imported" do
    article 1, feed: nil

    assert_equal 1, report.counts["waiting"]
    assert_equal 0, report.importable
  end

  # ── what is at work, and what waits ──

  test "working_on is the article being imported, or nil" do
    assert_nil report.working_on

    at_work = article(1, state: "importing")
    article(2, state: "importing")

    assert_equal at_work, report.working_on
  end

  test "importable leaves out what waits only for paused feeds, and counts an article of two feeds once" do
    paused = make_feed("paused", paused: true)
    other  = make_feed("other")
    article 1, feed: paused
    shared = article(2)
    other.feed_articles.create!(article: shared)

    assert_equal 1, report.importable
    assert_equal 2, report.counts["waiting"]
  end

  test "reading counts the readings that are queued or running" do
    %w[queued running finished failed].each { @feed.runs.create!(state: it) }

    assert_equal 2, report.reading
  end

  test "state is the queue's one row, made if there is none" do
    assert_difference("ImportQueue.count", 1) { assert_equal ImportQueue.current, report.state }
  end

  test "what has been asked once stays as it was" do
    once = report
    assert_equal [ 0, 0, 0 ], [ once.counts["waiting"], once.importable, once.reading ]

    article 1
    @feed.runs.create!

    assert_equal [ 0, 0, 0 ], [ once.counts["waiting"], once.importable, once.reading ]
  end

  # ── busy? ──

  test "not busy when nothing is at work, read or waiting" do
    refute_predicate report, :busy?
  end

  test "busy with an article at work, also while the queue is held" do
    article 1, state: "importing"
    ImportQueue.hold("gone")

    assert_predicate report, :busy?
  end

  test "busy while a feed is read" do
    @feed.runs.create!

    assert_predicate report, :busy?
  end

  test "busy while articles wait, unless the queue is held" do
    article 1
    assert_predicate report, :busy?

    ImportQueue.hold("gone")
    refute_predicate report, :busy?

    travel 6.minutes
    assert_predicate report, :busy?
  end

  test "articles of a paused feed do not make it busy" do
    @feed.pause
    article 1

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

  test "without an imported article that says when it began there is no pace, and no time left" do
    article 1
    article 2, state: "imported", imported_at: Time.current # adopted: never started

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

  test "an article tried again keeps its start, and is measured once it is imported" do
    imported(1, 10)
    article 2, state: "failed", started_at: 1.hour.ago

    assert_in_delta 10, report.pace, 0.001
  end

  test "what is left is the pace for each article that can be imported" do
    imported(1, 40)
    article 2
    article 3
    article 4, feed: nil

    assert_in_delta 80, report.left, 0.001
  end

  test "nothing that waits, no time left" do
    imported(1, 40)

    assert_nil report.left
  end
end
