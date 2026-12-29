# The jobs of readings, as the queue has them
module Reading::Jobs
  class << self
    # @return [Set<Integer>] numbers of the readings whose job still waits or is at work
    def unfinished(job = ReadSourceJob) = readings(SolidQueue::Job.where(finished_at: nil).where.missing(:failed_execution), job)

    # @return [Set<Integer>] of those that a worker has taken
    def at_work = readings(SolidQueue::Job.joins(:claimed_execution), ReadSourceJob)

    private
      def readings(jobs, job) = jobs.where(class_name: job.name).map { it.arguments["arguments"].last }.to_set
  end
end
