# What all jobs have in common
class ApplicationJob < ActiveJob::Base
  # Lets go of jobs that wait under a name that no class has any more, as after an update. None of them can
  # be done. What they were for is found again by TickJob, FindEnrichingJob and SweepJob.
  #
  # @return [Integer] how many
  def self.discard_unknown
    left = SolidQueue::Job.where(finished_at: nil)
    gone = left.distinct.pluck(:class_name).reject(&:safe_constantize)
    return 0 if gone.empty?

    left.where(class_name: gone).delete_all.tap { logger.warn "Discarded #{it} jobs of an earlier version: #{gone.sort.join(", ")}" }
  end

  # Automatically retry jobs that encountered a deadlock
  # retry_on ActiveRecord::Deadlocked

  # Most jobs are safe to ignore if the underlying records are no longer available
  # discard_on ActiveJob::DeserializationError
end
