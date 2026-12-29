require "test_helper"

# A reading may take an hour. What is done on a schedule does not wait for it.
class ReadingsQueueTest < ActiveSupport::TestCase
  WORKERS = YAML.safe_load(ERB.new(Rails.root.join("config/queue.yml").read).result, aliases: true).dig("production", "workers")

  # @return [Hash] the worker that takes a queue
  def worker(queue) = WORKERS.find { Array(it["queues"]).include?(queue) }

  test "readings have two threads that do nothing else" do
    reading = worker(ReadSourceJob.queue_name)

    assert_equal [ "readings", 2 ], reading.values_at("queues", "threads")
    [ TickJob, SweepJob, FindEnrichingJob, EnrichJob, ImportNextDocumentJob ].each { |job| assert_not_equal reading, worker(job.queue_name), job.name }
  end

  test "every queue that is used has a worker, and is missed on the page when it has none" do
    assert_empty Pipeline::Report::QUEUES.reject { worker(it) }
    assert_includes Pipeline::Report::QUEUES, ReadSourceJob.queue_name
  end
end
