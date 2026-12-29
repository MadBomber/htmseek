# Readings that nobody works on any more: their job never came, the process died, or
# the source does not answer. Until they are over, their source is not read.
module Reading::Lost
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

  # A decision stands even if the queue refused the job or a worker stopped part-way.
  def resume_losses
    waiting = nil
    confirmed_losses.eager(:source).all.each do |reading|
      next unless reading.source&.installed? && reading.still_gone? && reading.missing.any?

      waiting ||= Reading::Jobs.unfinished(ForgetLossesJob)
      reading.queue_losses unless waiting.include?(reading.id)
    end
  end

  # Those whose source does not answer. The thread may still hang, see Reading::Hanging.
  def release_overdue(now = Time.current)
    running.all.select { it.overdue?(now) }.each { it.fail_with("The source did not answer for #{it.patience.in_minutes.round} minutes, so this reading was given up") }
  end
end
