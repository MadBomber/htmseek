require "test_helper"

# The failed jobs that Solid Queue keeps
class LeftoverJobsTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  setup { @node = remember_document(1).node_id }

  # @return [SolidQueue::FailedExecution]
  def failed(job, error = RuntimeError.new("gone")) = SolidQueue::Job.enqueue(job).tap { it.failed_with(error) }.failed_execution

  def step(name, **params) = HTM::Jobs::ActiveJobRunner.new("HTM::Jobs::#{name}", params.transform_keys(&:to_s))
  def left = SolidQueue::FailedExecution.order(:id).ids

  test "the job of a step goes when its record is gone, and not before" do
    @collection.within { HTM::EnrichmentStamp.clear(@node, :tags) && HTM::StepFailures.record([ @node ], :tags, HTM::TagError.new("no")) }
    tags     = failed(step("GenerateTagsJob", node_id: @node))
    entities = failed(step("GenerateEntitiesJob", node_id: @node))
    failed(step("GenerateEmbeddingsBatchJob", node_ids: [ @node, 999_999_999 ]))
    failed(step("GenerateNothingJob", node_id: @node))

    assert_equal [ 3, [ tags.id ] ], [ LeftoverJobs.clear, left ]
    assert_not SolidQueue::Job.exists?(entities.job_id)
    @collection.within { HTM::EnrichmentStamp.mark(@node, :tags) }
    assert_equal [ 1, [], 0 ], [ LeftoverJobs.clear, left, LeftoverJobs.clear ]
  end

  test "a batch stays as long as its step failed with one of its memories" do
    HTM.db[:nodes].where(id: @node, namespace: @collection.namespace).update(embedding: nil)
    @collection.within { HTM::StepFailures.record([ @node ], :embedding, HTM::EmbeddingError.new("no")) }
    failed(step("GenerateEmbeddingsBatchJob", node_ids: [ 999_999_999, @node ]))
    assert_equal 0, LeftoverJobs.clear
  end

  test "only jobs that are no step are listed, the newest first, and are never cleared" do
    failed(step("GenerateTagsJob", node_id: @node))
    old, new = failed(SweepJob.new), failed(TickJob.new)
    LeftoverJobs.clear
    assert_equal [ [ new.id, old.id ], [ old.id, new.id ] ], [ LeftoverJobs.all.ids, left ]
  end

  test "a job that is done again waits in the queue" do
    LeftoverJobs.again(failed(SweepJob.new))
    assert_equal [ [], [ "SweepJob" ] ], [ left, SolidQueue::ReadyExecution.all.map { it.job.class_name } ]
  end

  test "a reading that failed is over, so its source is read anew" do
    reading = @source.add_reading({})
    reading.fail_with("odd")
    LeftoverJobs.again(failed(ReadSourceJob.new(@collection.id, reading.id)))

    assert_equal [ [], %w[queued failed] ], [ left, @source.readings_dataset.select_map(:state) ]
    assert_enqueued_with(job: ReadSourceJob)
    LeftoverJobs.again(failed(ReadSourceJob.new(@collection.id, 999_999_999)))
    assert_empty left, "its source was removed"
  end

  test "trying a document again, and a sweep, let go of what says nothing any more" do
    2.times do |at|
      failed(step("GenerateTagsJob", node_id: @node))
      at.zero? ? SweepJob.perform_now : Pipeline::Failures.new(@collection, @collection.documents_dataset).retry
      assert_empty left
    end
  end
end
