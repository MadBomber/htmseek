# The number that is another when the memory of a collection is, by which others know that what they keep is old
module Collection::Revised
  TELL_EVERY = 5 # seconds at least between two revisions

  # Says that its memory is another now: whoever keeps what they read of it reads again. As that is all of it,
  # the revision is raised every few seconds only; what comes in between is told to whoever asks later.
  #
  # @return [void]
  def changed!
    now  = Time.current
    late = Sequel.expr(told_at: (now - TELL_EVERY)..now) # not when told_at is ahead, as after the clock was set
    late = Sequel.function(:coalesce, late, false)
    row  = this.returning(:revision, :told_at, :untold).update(revision: Sequel.case({ late => :revision }, Sequel[:revision] + 1),
                                                               told_at: Sequel.case({ late => :told_at }, now), untold: late)
    values.merge!(row.first)
  end

  # The same, told at once: for the change that somebody made and looks at, as one who forgets a document
  #
  # @return [void]
  def changed_now!
    row = this.returning(:revision, :told_at, :untold).update(revision: Sequel[:revision] + 1, told_at: Time.current, untold: false)
    values.merge!(row.first)
  end

  # @return [Integer] a number that is another when the memory is
  def revision = untold && !(0..TELL_EVERY).cover?(Time.current - told_at) ? tell : super

  private
    # Raises the revision for what was not told yet. Nobody waits here for somebody who writes: then that is told next time.
    #
    # @return [Integer]
    def tell
      free = this.where(untold: true).for_update.skip_locked.select(:id)
      row  = self.class.dataset.where(id: free).returning(:revision, :told_at, :untold)
                 .update(revision: Sequel[:revision] + 1, told_at: Time.current, untold: false).first
      values.merge!(row || this.select(:revision, :told_at, :untold).naked.first)[:revision]
    end
end
