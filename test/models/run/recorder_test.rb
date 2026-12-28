require "test_helper"
require "support/scripted_models"
require "support/shelves"

# Each run of a job leaves a row
class Run::RecorderTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include ScriptedModels
  include Shelves

  class Odd < ApplicationJob
    def perform = raise(IOError, "first\nsecond")
  end

  setup do
    @source = attach_shelf
    put(ferns: "Ferns like damp shade.")
    @source.add_reading({}).take(@source.reader.list)
  end

  def runs(**only) = (only.empty? ? Run : Run.where(only)).order(:id).all
  def told(run) = [ run.job, run.step, run.outcome, run.collection_id ]

  test "a document that is stored, and each step of it" do
    with_models do
      ImportNextDocumentJob.perform_now
      assert_equal [ [ "ImportNextDocumentJob", "store", "done", @collection.id ] ], runs.map { told(it) }
      assert_equal [ book("ferns").id ], runs.sole.numbers("documents")
      work
    end
    tags = runs(step: "tags").sole
    assert_equal [ [ "GenerateTagsJob", "tags", "done", @collection.id ], [ book("ferns").node_id ], nil ], [ told(tags), tags.numbers("nodes"), tags.error ]
    assert_operator tags.seconds, :>, 0
    assert_equal Htmseek::Memory::Steps::ALL.map(&:to_s), Run.exclude(step: nil).exclude(step: "store").distinct.select_map(:step).sort_by { Htmseek::Memory::Steps::ALL.index(it.to_sym) }
  end

  test "a step that is tried again later did not finish, and one that failed for good says why" do
    with_models(broken: { tag_extractor: IOError.new("no server"), entity_extractor: HTM::ValidationError.new("unreadable") }) do
      ImportNextDocumentJob.perform_now
      work
    end
    assert_equal [ "again", "HTM::TagError", "Tag extraction failed: no server" ], runs(step: "tags").first.then { [ it.outcome, it.error, it.message ] }
    assert_equal [ "failed", true ], runs(step: "entities").first.then { [ it.outcome, it.message.end_with?("unreadable") ] }
    assert_not_equal "HTM::Jobs::PermanentFailure", runs(step: "entities").first.error
  end

  class Again < ApplicationJob
    retry_on(IOError, wait: 5) { }
    before_enqueue { raise ArgumentError, "no queue" if executions.positive? }
    def perform = raise(IOError, "away")
  end

  test "a job that could not be put into the queue again failed" do
    assert_raises(ArgumentError) { Again.perform_now }
    assert_equal "failed", runs.sole.outcome
  end

  test "what a job deals with itself counts as failed" do
    Htmseek::Memory::Store.stub(:new, ->(*) { raise HTM::ValidationError, "odd text" }) { ImportNextDocumentJob.perform_now }
    assert_equal [ [ "ImportNextDocumentJob", "store", "failed", @collection.id ] ], runs.map { told(it) }

    reading = @source.add_reading({})
    Reading.stub(:[], reading) { reading.stub(:start, -> { raise Htmseek::Unavailable, "away" }) { ReadSourceJob.perform_now(@collection.id, reading.id) } }
    assert_equal [ "failed", nil, "away", [ reading.id ] ], runs(job: "ReadSourceJob").sole.then { [ it.outcome, it.step, it.message, it.numbers("readings") ] }
  end

  test "an enricher's error, and what it was asked about" do
    batch = Struct.new(:call).new(IOError.new("no answer"))
    Htmseek::Enriching.stub(:find, true) { Htmseek::Enriching::Batch.stub(:new, ->(*) { batch }) { EnrichJob.perform_now(@collection.id, "notes", [ 3, 4 ]) } }
    assert_equal [ [ "EnrichJob", "enricher:notes", "failed", @collection.id ], [ 3, 4 ] ], runs.sole.then { [ told(it), it.numbers("documents") ] }
  end

  test "a job that raises has the first line of what it said" do
    assert_raises(IOError) { Odd.perform_now }
    assert_equal [ "failed", "IOError", "first", {} ], runs.sole.then { [ it.outcome, it.error, it.message, it.about.to_h ] }
  end

  test "what runs every minute leaves nothing, unless it fails" do
    TickJob.perform_now
    assert_empty runs(job: "TickJob")
    ImportQueue.stub(:align, -> { raise IOError, "gone" }) { assert_raises(IOError) { TickJob.perform_now } }
    assert_equal "failed", runs(job: "TickJob").sole.outcome
  end

  test "a job is done although its run cannot be written down" do
    Run.stub(:dataset, -> { raise Sequel::DatabaseConnectionError, "away" }) { without_models { assert_nothing_raised { ImportNextDocumentJob.perform_now } } }
    assert_empty runs
    assert_predicate book("ferns"), :stored?

    gone = Run::Recorder.new(ImportNextDocumentJob.new, 1.0)
    gone.stub(:row, { job: nil }) { assert_nil gone.call }
    assert_empty runs, "a statement that is refused does not spoil the transaction around it"
  end

  test "a kept answer is of its collection too, and one that is gone of none" do
    note = @collection.answers { Htmseek::Memory.with("Atlas Crew", namespace: @collection.answers_namespace) { |htm| without_models { htm.remember("Said so.") } } }
    [ note, 999_999_999 ].each { |id| Run::Recorder.new(HTM::Jobs::ActiveJobRunner.new("HTM::Jobs::GenerateEmbeddingJob", { "node_id" => id }), 1.0).call }
    assert_equal [ @collection.id, nil ], runs.map(&:collection_id)
  end
end
