# The jobs of readings, as the queue has them
module Reading::Jobs
  class << self
    # @return [Set<Integer>] numbers of the readings whose job still waits or is at work
    def unfinished = readings(SolidQueue::Job.where(finished_at: nil).where.missing(:failed_execution))

    # @return [Set<Integer>] of those that a worker has taken
    def at_work = readings(SolidQueue::Job.joins(:claimed_execution))

    private
      def readings(jobs) = jobs.where(class_name: ReadSourceJob.name).map { it.arguments["arguments"].last }.to_set
  end
end
