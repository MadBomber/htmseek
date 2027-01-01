# The jobs of readings, as the queue has them
module Reading::Jobs
  class << self
    # @return [Set<Integer>] numbers of the readings whose job still waits or is at work
    def unfinished(job = ReadSourceJob) = readings(SolidQueue::Job.where(finished_at: nil).where.missing(:failed_execution), job)

    # @return [Set<Integer>] of those that a worker has taken
    def at_work = readings(SolidQueue::Job.joins(:claimed_execution), ReadSourceJob)

    # @param job [Class] of the jobs
    # @return [Hash{Integer => Array<Time>}] when they failed, by the number of the reading, as long as nobody let go of them
    def failures(job)
      failed = SolidQueue::FailedExecution.joins(:job).includes(:job).merge(SolidQueue::Job.where(class_name: job.name))
      failed.group_by { it.job.arguments["arguments"].last }.transform_values { |all| all.map(&:created_at) }
    end

    private
      def readings(jobs, job) = jobs.where(class_name: job.name).map { it.arguments["arguments"].last }.to_set
  end
end
