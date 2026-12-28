require "test_helper"
require "support/queue_rows"
require "support/statements"

# What the page Jobs shows
class JobBoardTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include QueueRows
  include Statements

  setup { @collection = make_collection("Plants") }

  def board(**) = JobBoard.new(@collection, **)

  def run_of(outcome, ago = 0.seconds, job: "GenerateTagsJob", step: "tags", about: {}, **)
    Run.create(job:, step:, outcome:, about: Sequel.pg_jsonb(about), seconds: 2.0, finished_at: Time.current - ago, collection_id: @collection.id, **)
  end

  test "an installation in which nothing happened yet" do
    [ board, JobBoard.new(nil) ].each do |empty|
      assert_equal [ [], [], 0, nil, nil ], empty.then { [ it.errors, it.times, it.came_to("done"), it.since, it.behind ] }
      assert_equal [ 0, 0, 0, nil, nil, [] ], empty.now.then { [ it.waiting, it.running, it.later, it.oldest, it.next_later, it.processes ] }
      assert_not_predicate empty, :busy?
    end
    assert_empty JobBoard.new(nil).steps
  end

  test "what waits, runs and is done later, of all collections" do
    2.times { in_queue(step("GenerateTagsJob", node_id: 1)) }
    in_queue(TickJob.new)
    running(SweepJob.new)
    in_queue(SweepJob.new, at: 1.hour.from_now)

    now = board.now
    assert_equal [ { "feeds" => 1, "htm" => 2 }, 3, 1, 1 ], [ now.by_queue, now.waiting, now.running, now.later ]
    assert_in_delta 1.hour.from_now, now.next_later, 5
    assert_in_delta Time.current, now.oldest, 5
    assert_predicate board, :busy?
  end

  test "a process that is quiet for long is gone" do
    old, new = worker(heard: 6.minutes.ago), worker
    assert_equal [ true, false ], [ old, new ].map { board.now.gone?(it) }
  end

  test "tile, bars and list of the failures agree" do
    failed_document("a")
    failed_document("b", error: IOError.new("away"))
    failed_document("c", step: :entities, error: IOError.new("away"))

    assert_equal 3, board.errors.sum(&:count)
    assert_equal 3, board.steps.sum(&:failed)
    behind = board(mark: "error:IOError").behind
    assert_equal [ 2, 2, "IOError", { error: "IOError" } ], [ behind.total, behind.rows.size, behind.title, behind.all_again ]
    assert_equal board.steps.find { it.name == "tags" }.failed, board(mark: "step:tags").behind.total
  end

  test "behind a step is what failed, then what waits" do
    failed  = failed_document("a")
    waiting = remember_document("b").tap { |one| @collection.within { HTM::EnrichmentStamp.clear(one.node_id, :tags) } }

    behind = board(mark: "step:tags").behind
    assert_equal [ [ "failed", failed.title, { step: "tags", document: failed.id } ], [ "waiting", waiting.title, nil ] ], behind.rows.map { [ it.state, it.about.sole.name, it.again ] }
    assert_equal [ 2, "Tags" ], [ behind.total, behind.title ]
    assert_equal [ 1, 2 ], JobBoard::Behind::Step.new(board, "tags", limit: 1).then { [ it.rows.size, it.total ] }
    assert_empty Pipeline.new(@collection).waiting_for("nonsense", 9)
  end

  test "behind a time is what was run then, the failed first" do
    document = remember_document("a")
    gone     = remember_document("b").tap { |one| one.destroy }
    run_of("done", about: { nodes: [ document.node_id ] })
    run_of("failed", error: "IOError", message: "away", about: { documents: [ gone.id ] })
    run_of("done", 30.hours)

    span   = board.span
    behind = board(mark: "time:#{span.key(span.starts.last)}").behind
    rows   = behind.rows.map { [ it.what, it.state, it.message, it.about.map(&:name) ] }
    skip "the hour ended just now" if rows.empty?
    assert_equal [ [ "Tags", "failed", "away", [] ], [ "Tags", "done", nil, [ document.title ] ] ], rows
    assert_equal [ 2, nil, span.label(span.starts.last) ], [ behind.total, behind.all_again, behind.title ]
    assert_equal [ 1, 1, 0 ], %w[done failed again].map { board.came_to(it) }
  end

  test "a mark that the page does not show is none" do
    [ nil, "", "step", "step:nonsense", "time:nonsense", "error:", "<b>:x", "constructor:x" ].each { assert_nil board(mark: it).mark, it.inspect }
    assert_equal "error:A::B", board(mark: "error:A::B").mark.to_s
    assert_equal [ 0, [], nil ], board(mark: "error:A::B").behind.then { [ it.total, it.rows, it.all_again ] }
  end

  test "since when is told only while less is written down than was asked for" do
    run_of("done", 2.days)
    assert_nil board.since
    assert_in_delta 2.days.ago, board(span: "7d").since, 5
  end

  test "the steps take their time, in their order, also one of a plugin that is gone" do
    run_of("done", step: "enricher:old_notes")
    run_of("done", step: "relationships")
    run_of("done")
    assert_equal [ [ "Tags", 2.0 ], [ "Relationships", 2.0 ], [ "Old notes", 2.0 ] ], board.times
  end

  test "the tasks with their names, and when they were done last" do
    make = ->(key, **more) { SolidQueue::RecurringTask.create!(key:, schedule: "every hour", **more) }
    make.("sweep", class_name: "SweepJob")
    make.("clear_finished_jobs", command: "1")
    make.("odd", command: "1")
    run_of("done", 3.hours, job: "SweepJob", step: nil)

    tasks = board.tasks.index_by(&:key)
    assert_equal [ "Clear finished jobs", "odd", "Look for steps that got lost" ], tasks.values_at("clear_finished_jobs", "odd", "sweep").map(&:name)
    assert_in_delta 3.hours.ago, tasks["sweep"].last, 5
    assert_nil tasks["odd"].last
    assert_operator tasks["odd"].next, :>, Time.current
  end

  test "when a task was done last is looked up for each, not read from all runs" do
    run_of("done", 3.hours, job: "SweepJob", step: nil)
    run_of("done", 9.days, job: "FindEnrichingJob", step: nil)
    SolidQueue::RecurringTask.create!(key: "enrichers", schedule: "every hour", class_name: "FindEnrichingJob")
    assert_nil board.tasks.sole.last, "too long ago to look for"

    # Not the plan: on a few rows PostgreSQL may choose another index by chance
    assert_equal %i[job finished_at], Run.db.indexes(:htmseek_runs).fetch(:htmseek_runs_job)[:columns]
    query = statements_of { board.tasks }.grep(/htmseek_runs/).sole
    assert_match(/SELECT max\("finished_at"\) FROM "htmseek_runs" WHERE .*"job" = "jobs"\."name".* FROM \(VALUES /, query)
    assert_no_match(/GROUP BY/, query)
  end

  test "the kept answers that wait or failed" do
    assert_equal({ waiting: 0, failed: 0 }, board.answers)
  end

  # ── the lists ──

  def list(state, **) = JobBoard::List.new(state:, **)

  test "the jobs of a state, a page at a time and of one queue" do
    document = remember_document("a")
    3.times { in_queue(step("GenerateTagsJob", node_id: document.node_id)) }
    in_queue(TickJob.new)

    assert_equal [ [ "Tags", [ document.title ], "htm" ], [ "Read the sources that are due", [], "feeds" ] ], list("waiting").rows.map { [ it.what, it.about.map(&:name), it.queue ] }.uniq
    assert_equal [ 4, 1, false, true ], [ list("waiting").total, list("waiting", page: 2, size: 3).rows.size, list("waiting", page: 2, size: 3).more?, list("waiting", size: 3).more? ]
    assert_equal [ 1, 0 ], [ list("waiting", queue: "feeds").total, list("waiting", queue: "none").rows.size ]
    assert_equal [ "waiting", 1 ], list("nonsense", page: "-3").then { [ it.state, it.page ] }
  end

  test "what jobs are about, whoever is gone of it" do
    document, source = remember_document("a"), @source
    reading = source.add_reading({})
    in_queue(ReadSourceJob.new(@collection.id, reading.id))
    in_queue(EnrichJob.new(@collection.id, "notes", [ document.id, 999_999_999 ]))
    in_queue(step("GenerateEmbeddingsBatchJob", node_ids: [ 999_999_999 ]))
    in_queue(step("CurateTagsJob"))
    in_queue(TickJob.new).update_columns(class_name: "GoneJob", arguments: nil)

    assert_equal [ [ "CurateTagsJob", [] ], [ "Embedding", [] ], [ "GoneJob", [] ], [ "Notes", [ document.title ] ], [ "Read a source", [ source.name ] ] ],
                 list("waiting").rows.map { [ it.what, it.about.map(&:name) ] }.sort
  end

  test "failed jobs with what went wrong, those that are done later with their time, and what runs" do
    failed_job(step("GenerateTagsJob", node_id: 1))
    left = failed_job(SweepJob.new, IOError.new("away"))
    in_queue(SweepJob.new, at: 1.hour.from_now)
    running(TickJob.new)

    assert_equal [ [ left.id, "IOError: away" ] ], list("failed").rows.map { [ it.failure, it.message ] }
    assert_in_delta 1.hour.from_now, list("later").rows.sole.at, 5
    assert_equal "Read the sources that are due", list("running").rows.sole.what
  end

  test "however many rows a list has, it asks the same number of queries" do
    asked = [ 1, 20 ].map do |count|
      count.times { |at| in_queue(step("GenerateTagsJob", node_id: remember_document("#{count}-#{at}").node_id)) }
      list("waiting").rows # the first time, the columns of the tables are asked for as well
      statements_of { list("waiting").rows }.size
    end
    assert_equal asked.first, asked.last
  end
end
