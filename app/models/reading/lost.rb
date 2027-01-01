# Readings that nobody works on any more: their job never came, the process died, or
# the source does not answer. Until they are over, their source is not read.
module Reading::Lost
  LONGEST_PAUSE = 24 * 60 # minutes between two tries to take for gone what was confirmed

  # After a restart: nobody reads these any more
  def release_interrupted = running.all.each { it.break_off("Interrupted by a restart") }

  # Those that have no job: it could not be stored, or somebody deleted it. One whose job still waits, behind
  # long readings of other sources, is not lost.
  def release_lost(now = Time.current)
    since = now - lost_after # outside the block, where a bare name is a column
    lost  = queued.where { created_at < since }.all
    return if lost.empty?

    waiting = Reading::Jobs.unfinished
    lost.each { it.break_off("The job that should read it never came") unless waiting.include?(it.id) }
  end

  # A decision stands even if the queue refused the job or a worker stopped part-way. After a failure the next
  # try waits, so that a job that always fails does not leave a failed one behind every minute.
  def resume_losses(now = Time.current)
    left = confirmed_losses.eager(:source).all.select { it.source&.installed? && it.still_gone? && it.missing.any? }
    return if left.empty?

    waiting  = Reading::Jobs.unfinished(ForgetLossesJob)
    failures = Reading::Jobs.failures(ForgetLossesJob)
    left.each { it.queue_losses unless waiting.include?(it.id) || now < next_try(failures.fetch(it.id, [])) }
  end

  # @param failures [Array<Time>] of one reading's jobs
  # @return [Time] a minute after the first failure, then twice as long after each, up to a day
  def next_try(failures)
    return Time.at(0) if failures.empty?

    failures.max + [ 2**(failures.size - 1).clamp(0, 12), LONGEST_PAUSE ].min.minutes
  end

  # Those whose source does not answer. The thread may still hang, see Reading::Hanging.
  def release_overdue(now = Time.current)
    running.all.select { it.overdue?(now) }.each { it.fail_with("The source did not answer for #{it.patience.in_minutes.round} minutes, so this reading was given up") }
  end
end
