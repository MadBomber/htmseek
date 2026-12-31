# The failed jobs that Solid Queue keeps until somebody lets go of them. Those that do a step of HTM
# are only a trace: what failed is in HTM's own records, which the pages count and try again. The
# others, as the reading of a source or a task on a schedule, are known from here alone.
class LeftoverJobs
  SLICE = 500

  class << self
    # @return [ActiveRecord::Relation] failed jobs that are no step of a document, the newest first
    def all = failed.merge(steps.invert_where).order(id: :desc)

    # Lets go of the jobs of steps that did not fail any more: they were done since, or are asked for again
    #
    # @return [Integer] how many
    def clear = failed.merge(steps).in_batches(of: SLICE).sum { |jobs| discard(settled(jobs.to_a)) }

    # Does one again. A reading that failed is over, so its source is read anew.
    #
    # @param execution [SolidQueue::FailedExecution] of .all
    # @return [void]
    def again(execution)
      job = execution.job
      return execution.retry unless job.class_name == ReadSourceJob.name

      ReadSourceJob.anew(*job.arguments["arguments"])
      execution.discard
    end

    private
      def failed = SolidQueue::FailedExecution.joins(:job).includes(:job)
      def steps  = SolidQueue::Job.where(class_name: QueuedSteps::RUNNER)

      # @param executions [Array<SolidQueue::FailedExecution>]
      # @return [Array<SolidQueue::Job>] those with a step that failed with none of its memories
      def settled(executions)
        jobs  = executions.map(&:job).index_with { QueuedSteps.read(it) }
        known = HTM.db[:step_failures].where(node_id: jobs.values.flat_map(&:last).uniq).select_map(%i[node_id step]).to_set
        jobs.reject { |_, (step, node_ids)| node_ids.any? { known.include?([ it, step.to_s ]) } }.keys
      end

      def discard(jobs) = jobs.size.tap { SolidQueue::FailedExecution.discard_all_from_jobs(jobs) }
  end
end
