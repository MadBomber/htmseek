# A source that cannot be read is asked ever more rarely: the first time an interval later,
# then twice as long after each failure in a row, up to a day
module Source::Failing
  LONGEST = 24 * 60 # minutes; a source that is read more rarely than that keeps its interval
  EARLY   = [ 15, 60, 4 * 60 ].freeze # minutes to the next try after a reading broke off part-way, by failures in a row
  SOONEST = 60 # minutes to such a try where the plugin wants more than that between readings

  # @return [Integer] minutes from the last failure to the next reading
  def pause_after_failures = [ interval * (2**(failures - 1).clamp(0, 12)), [ interval, LONGEST ].max ].min

  # @return [Boolean]
  def failing? = failures > 1

  # @param now [Time] at which a reading failed
  # @param soon [Boolean] whether the source went away while its documents were asked for: the rest is tried early
  # @param wait [Numeric, nil] seconds for which the source asked to be left alone
  # @return [void]
  def note_failure(now = Time.current, soon: false, wait: nil)
    this.update(failures: Sequel[:failures] + 1)
    refresh
    failures == 1 ? rest(now) : this.update(next_read_at: now + pause_after_failures.minutes)
    try_early(now) if soon
    leave_alone(now + wait) if wait
  end

  # After a reading broke off part-way: the next one comes after 15 minutes, then after 1 and 4 hours, and never
  # later than it would have come anyway. That may be sooner than its plugin lets it be read, as it only goes on
  # with what was begun, but then it is not sooner than after an hour
  #
  # @return [void]
  def try_early(now = Time.current)
    wait  = EARLY[failures - 1] or return
    early = now + [ wait, [ intervals.least, SOONEST ].min ].max.minutes
    this.where(Sequel[{ next_read_at: nil }] | (Sequel[:next_read_at] > early)).update(next_read_at: early)
    refresh
  end

  # What the source asks for counts before everything else: nothing is read on schedule until then
  #
  # @param time [Time]
  # @return [void]
  def leave_alone(time)
    this.where(Sequel[{ next_read_at: nil }] | (Sequel[:next_read_at] < time)).update(next_read_at: time)
    refresh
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
