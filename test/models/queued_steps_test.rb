require "test_helper"

# The steps that wait in Solid Queue
class QueuedStepsTest < ActiveSupport::TestCase
  # Puts one of HTM's jobs into the queue, as HTM does
  def wait_for(job, params, runner: HTM::Jobs::ActiveJobRunner) = SolidQueue::Job.enqueue(runner.new("HTM::Jobs::#{job}", params))

  test "each step with the memories it waits for, but not what is finished or failed, nor other jobs" do
    wait_for("GenerateEmbeddingJob", { "node_id" => 1 })
    wait_for("GenerateEmbeddingsBatchJob", { "node_ids" => [ 2, 3 ] })
    wait_for("GenerateTagsJob", { "node_id" => 4 })
    wait_for("GenerateTagsJob", { "node_id" => 5 }).finished!
    wait_for("GenerateTagsJob", { "node_id" => 6 }).failed_with(RuntimeError.new("gone"))
    SolidQueue::Job.enqueue(TickJob.new)

    assert_equal({ embedding: Set[1, 2, 3], tags: Set[4] }, QueuedSteps.all)
  end
end
