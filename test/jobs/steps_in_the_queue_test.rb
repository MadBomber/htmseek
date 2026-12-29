require "test_helper"
require "support/scripted_models"
require "support/shelves"

# A document is stored first, and what the models make of it are jobs of their own
class StepsInTheQueueTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include ScriptedModels
  include Shelves

  setup do
    @source = attach_shelf
    put(ferns: "Ferns like damp shade.")
    @source.add_reading({}).take(@source.reader.list)
  end

  def found(words) = @collection.within { Htmseek::Memory.with { |htm| htm.recall(words, strategy: :fulltext) } }
  def stamps = @collection.within { Htmseek::Memory::Steps.missing(book("ferns").node_ids) }.select { |_, ids| ids.any? }.keys

  test "a document is found by its words before any model was asked, and then every step is done" do
    with_models do
      ImportNextDocumentJob.perform_now

      assert_match(/damp shade/, found("damp shade").sole)
      assert_empty asked
      assert_equal Htmseek::Memory::Steps::ALL.without(:relationships), stamps, "relations come after the embedding"
      assert_equal %w[GenerateEmbeddingJob GenerateTagsJob GeneratePropositionsJob GenerateEntitiesJob].map { [ it, book("ferns").node_id ] }, queued_steps

      work
      assert_empty stamps
      assert_equal ScriptedModels::ROLES, asked.uniq
    end
  end

  test "they wait in the queue htm, the quick ones first and behind what the robots note down" do
    with_models do
      ImportNextDocumentJob.perform_now
      Htmseek::Memory.with("Atlas Crew", namespace: @collection.answers_namespace) { |htm| @collection.answers { htm.remember("The crew said so.") } }

      waiting = enqueued_jobs.select { it["queue_name"] == "htm" }
      assert_equal [ 10, 20, 20, 20, 0, 0 ], waiting.map { it["priority"] }
    end
  end

  # @param waiting [Integer] slow steps that the collection is taken to have waiting
  # @return [Integer] the priority of a job in a namespace then
  def priority_with(waiting, job = "GenerateTagsJob", namespace = @collection.namespace)
    backlog = Object.new.tap { |fake| fake.define_singleton_method(:slow_steps) { |upto:| [ waiting, upto ].min } }
    Htmseek::Memory::Backlog.stub(:new, backlog) { Htmseek::Memory::Steps.priority("HTM::Jobs::#{job}", namespace) }
  end

  test "a slow step is later by one for each hundred that its collection has waiting, and no later than 40" do
    assert_equal [ 20, 20, 21, 27, 40, 40 ], [ 0, 99, 100, 777, 2000, 9000 ].map { priority_with(it) }
    assert_equal 10, priority_with(9000, "GenerateEmbeddingJob"), "a quick step is before all slow ones"
    assert_equal 0, priority_with(9000, "GenerateTagsJob", @collection.answers_namespace)
  end

  test "the priorities rise as documents are stored, and jobs that wait keep theirs" do
    put(**(1..33).to_h { [ :"book#{it}", "Book #{it} is about moss." ] })
    @source.add_reading({}).take(@source.reader.list)

    with_models do
      2.times { ImportNextDocumentJob.perform_now }

      by_job = enqueued_jobs.select { it["queue_name"] == "htm" }.group_by { it["arguments"].first.demodulize }.transform_values { |jobs| jobs.map { it["priority"] } }
      assert_equal [ [ 10 ] * 34, [ 20 ] * 33 + [ 21 ], [ 20 ] * 33 + [ 21 ], [ 20 ] * 33 + [ 21 ] ], by_job.values_at("GenerateEmbeddingJob", "GenerateTagsJob", "GeneratePropositionsJob", "GenerateEntitiesJob")
    end
  end

  test "the backlog counts the slow steps and the pieces that wait in its collection, up to where it is told" do
    put(moss: "Moss grows on stone.")
    @source.add_reading({}).take(@source.reader.list)
    other = attach_shelf(collection: make_collection)
    other.add_reading({}).take(other.reader.list)
    backlog = Htmseek::Memory::Backlog.new(@collection)

    with_models do
      ImportNextDocumentJob.perform_now
      assert_equal [ 6, 4, 2 ], [ backlog.slow_steps(upto: 100), backlog.slow_steps(upto: 4), backlog.pieces_waiting ]
      assert_equal 2, Htmseek::Memory::Backlog.new(other.collection).pieces_waiting

      @collection.within { HTM::EnrichmentStamp.mark(book("moss").node_id, :tags) }
      assert_equal [ 5, 2 ], [ backlog.slow_steps(upto: 100), backlog.pieces_waiting ]
      work
      assert_equal [ 0, 0 ], [ backlog.slow_steps(upto: 100), backlog.pieces_waiting ]
    end
  end

  test "stored again, only what is missing is asked for" do
    with_models do
      ImportNextDocumentJob.perform_now
      clear_enqueued_jobs
      @collection.within { HTM::EnrichmentStamp.mark(book("ferns").node_id, :tags) }
      DocumentImport.new(book("ferns")).call

      assert_equal %w[GenerateEmbeddingJob GeneratePropositionsJob GenerateEntitiesJob], queued_steps.map(&:first)
    end
  end

  test "a step that is done twice asks its model once" do
    with_models do
      ImportNextDocumentJob.perform_now
      twice = enqueued_jobs.map { it["arguments"] }.select { it.first.to_s.start_with?("HTM::") }
      work
      calls = asked.size
      twice.each { |name, params| HTM::Jobs::ActiveJobRunner.perform_now(name, params.slice("node_id", "robot_id")) }

      assert_equal calls, asked.size
    end
  end

  # Runs the tags of the one document with a model that does not answer, and with PostgreSQL away for what is
  # noted down about the document
  def fail_without_database
    with_models(broken: { tag_extractor: IOError.new("no server") }) do
      ImportNextDocumentJob.perform_now
      tags = waiting_steps.find { it["arguments"].first.end_with?("TagsJob") }
      clear_enqueued_jobs
      Htmseek::Memory::Landing.stub(:of, ->(*) { raise Sequel::DatabaseConnectionError, "away" }) { yield tags }
    end
  end

  test "a step is tried again although PostgreSQL is away when it goes back into the queue" do
    fail_without_database do |tags|
      assert_nothing_raised { do_step(tags) }
      assert_equal [ [ "GenerateTagsJob", book("ferns").node_id ] ], queued_steps
    end
    assert_equal "again", Run.where(step: "tags").first.outcome
  end

  test "a step that is asked for while PostgreSQL is away is not put into the queue" do
    fail_without_database do |tags|
      assert_raises(Sequel::DatabaseConnectionError) { HTM::Jobs::ActiveJobRunner.perform_later("HTM::Jobs::GenerateTagsJob", { "node_id" => book("ferns").node_id }) }
      assert_empty queued_steps
    end
  end

  test "a document that was forgotten has no step to do" do
    with_models do
      ImportNextDocumentJob.perform_now
      Htmseek::Memory::Store.new(@collection).forget(book("ferns"), by: "ann@example.org")
      work

      assert_empty asked
    end
  end
end

class HtmThreadsTest < ActiveSupport::TestCase
  def workers = ActiveSupport::ConfigurationFile.parse(Rails.root.join("config/queue.yml"))["test"]["workers"].to_h { it.values_at("queues", "threads") }

  test "the queue htm has as many threads as the setting says, one at first" do
    assert_equal [ 1, 1 ], workers.values_at("htm", "import")
    Htmseek::Settings.set("core", "htm_threads", 3, by: "ann@example.org")
    assert_equal [ 3, 1 ], workers.values_at("htm", "import")
  end

  test "every queue that something is put into has a worker" do
    tasks  = ActiveSupport::ConfigurationFile.parse(Rails.root.join("config/recurring.yml"))["production"].each_value.map { it["queue"] || SolidQueue::RecurringJob.queue_name }
    queues = [ *tasks, *[ ImportNextDocumentJob, ReadSourceJob, EnrichJob, SweepJob, HTM::Jobs::ActiveJobRunner ].map(&:queue_name) ]
    assert_empty queues.map(&:to_s) - workers.keys.flatten
  end

  # Nothing is put there until step 6.2
  test "the queue readings has two threads of its own" do
    assert_equal 2, workers["readings"]
  end

  test "without a memory it is what the setting starts with" do
    Htmseek::Settings.stub(:get, ->(*) { raise Sequel::DatabaseConnectionError, "gone" }) { assert_equal 1, ImportQueue.htm_threads }
  end
end
