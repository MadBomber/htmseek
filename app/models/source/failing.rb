# A source that cannot be read is asked ever more rarely: the first time an interval later,
# then twice as long after each failure in a row, up to a day
module Source::Failing
  LONGEST = 24 * 60 # minutes; a source that is read more rarely than that keeps its interval

  # @return [Integer] minutes from the last failure to the next reading
  def pause_after_failures = [ interval * (2**(failures - 1).clamp(0, 12)), [ interval, LONGEST ].max ].min

  # @return [Boolean]
  def failing? = failures > 1

  # @param now [Time] at which a reading failed
  # @return [void]
  def note_failure(now = Time.current)
    this.update(failures: Sequel[:failures] + 1)
    refresh
    failures == 1 ? rest(now) : this.update(next_read_at: now + pause_after_failures.minutes)
  end

  # A reading came to an end, or somebody wants to try it again
  #
  # @return [void]
  def recover(now = Time.current)
    soon = now + interval.minutes
    this.where { failures > 0 }.update(failures: 0, next_read_at: Sequel.function(:least, :next_read_at, soon))
    refresh
  end
end
