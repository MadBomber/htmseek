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

  # @param pieces [Integer] that are finished
  # @param seconds [Hash{String => Float}] that each slow step took with each
  def finished(pieces, seconds = { "tags" => 10.0, "propositions" => 30.0, "entities" => 20.0 }, from: 1, collection: @collection)
    pieces.times do |at|
      seconds.each { |step, took| Run.create(job: "Job", step:, outcome: "done", about: Sequel.pg_jsonb({ nodes: [ from + at ] }), seconds: took, collection_id: collection.id) }
    end
  end

  test "the time left follows the pieces, not the documents: 9 documents of 1 piece and 40 of 16" do
    9.times { make_document("short#{it}") }
    40.times { make_document("long#{it}", text: "x" * 16 * HTM.config.chunking.chunk_size) }
    finished 20

    assert_equal [ 649, 60.0 ], [ report.pieces_left, report.pace ]
    assert_in_delta 649 * 60.0, report.left
    Htmseek::Settings.set("core", "htm_threads", 2, by: "a@example.com")
    assert_in_delta 649 * 30.0, report.left
  end

  test "with fewer than 20 finished pieces the time left is not known yet, and with nothing to do there is none" do
    make_document 1
    finished 19
    finished 1, { "tags" => 10.0, "entities" => 20.0 }, from: 50
    finished 40, collection: make_collection
    assert_equal [ nil, nil ], [ report.pace, report.left ]

    finished 1, { "propositions" => 5.0 }, from: 50
    assert_equal [ 60.0, 60.0 ], [ report.pace, report.left ]
    Document.dataset.delete
    assert_nil report.left
  end

  test "the time of a piece is that of its last runs, the median, whatever failed or was quick" do
    finished 21
    finished 20, { "tags" => 1.0, "propositions" => 1.0, "entities" => 1.0 }, from: 100
    Run.create(job: "Job", step: "tags", outcome: "failed", about: Sequel.pg_jsonb({ nodes: [ 1 ] }), seconds: 900.0, collection_id: @collection.id)
    Run.create(job: "Job", step: "embedding", outcome: "done", about: Sequel.pg_jsonb({ nodes: [ 1 ] }), seconds: 900.0, collection_id: @collection.id)

    assert_in_delta 60.0, report.pace, 0.001, "of 41 pieces the one in the middle"
  end

  test "the pieces of a document that is stored are those on which a slow step waits" do
    make_document "paused", source: make_source("paused", paused: true)
    backlog = Object.new.tap { |fake| fake.define_singleton_method(:pieces_waiting) { 7 } }

    Htmseek::Memory::Backlog.stub(:new, backlog) { assert_equal 7, report.pieces_left }
  end
end
