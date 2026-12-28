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

  test "without a memory it is what the setting starts with" do
    Htmseek::Settings.stub(:get, ->(*) { raise Sequel::DatabaseConnectionError, "gone" }) { assert_equal 1, ImportQueue.htm_threads }
  end
end
