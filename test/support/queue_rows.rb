# Jobs as Solid Queue keeps them, without a worker
module QueueRows
  # @param job [ActiveJob::Base]
  # @return [SolidQueue::Job] that waits
  def in_queue(job, at: Time.current) = SolidQueue::Job.enqueue(job, scheduled_at: at)

  # @return [ActiveJob::Base] one of HTM's
  def step(name, **params) = HTM::Jobs::ActiveJobRunner.new("HTM::Jobs::#{name}", params.transform_keys(&:to_s))

  # @return [SolidQueue::FailedExecution]
  def failed_job(job, error = RuntimeError.new("gone")) = in_queue(job).tap { it.failed_with(error) }.failed_execution

  def running(job)
    SolidQueue::ReadyExecution.where(job_id: in_queue(job).id).delete_all
    SolidQueue::ClaimedExecution.create!(job: SolidQueue::Job.last, process: worker)
  end

  # @return [SolidQueue::Process]
  def worker(queues: "*", heard: Time.current)
    SolidQueue::Process.create!(kind: "Worker", name: "worker #{SecureRandom.hex(3)}", pid: 1, last_heartbeat_at: heard, metadata: { queues:, thread_pool_size: 2 })
  end

  # A document in the memory of which a step failed
  #
  # @return [Document]
  def failed_document(key, step: :tags, error: HTM::TagError.new("odd reply"), **)
    remember_document(key, **).tap do |document|
      document.collection.within do
        HTM::EnrichmentStamp.clear(document.node_id, step)
        HTM::StepFailures.record([ document.node_id ], step, error)
      end
    end
  end
end
