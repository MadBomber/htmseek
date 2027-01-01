# How a reading ends, and when it must
module Reading::Ending
  # The source could not be read
  #
  # @param wait [Numeric, nil] seconds for which the source asked to be left alone
  # @return [self]
  def fail_with(message, wait: nil) = end_with(message) { |now| source.note_failure(now, soon: @broke_off, wait:) }

  # The same, when that is no fault of the source
  #
  # @return [self]
  def break_off(message) = end_with(message) { |now| source.rest(now) }

  # @return [ActiveSupport::Duration] that it may take, from the time when its job began it
  def patience = Reading::Budget::TIMES * Htmseek::Settings.section(source.kind, source:).fetch("reading_minutes", 60).minutes

  # @param now [Time]
  # @return [Boolean]
  def overdue?(now) = !started_at.nil? && now >= started_at + patience

  # @return [Boolean] whether it left nothing open: it asked for everything, all of it answered, and nothing was missing
  def settled? = !held && left_over.zero? && failed.zero? && source.refusals_dataset.where(what: "doubt").empty?

  private
    # Ends it, unless it is over already: a thread that comes back after its reading was given up changes
    # nothing any more, and its source has not failed a second time.
    #
    # @param columns [Hash] what it ends with, beside what was set on it and not saved yet
    # @return [Boolean] whether it was still going on
    def end_as(state, now, **columns)
      set(**columns, state:, finished_at: now)
      ended = this.going_on.update(values.slice(*changed_columns)) == 1
      ended ? changed_columns.clear : refresh
      ended
    end

    # @yieldparam now [Time] unless it was over, or its source was removed
    def end_with(message)
      now = Time.current
      return self unless end_as("failed", now, error: self.class.short(message))

      if source
        yield now
        source.readings_dataset.clear_quiet(now)
      end
      self
    end

    # @return [self]
    def finish(**counts)
      now = Time.current
      return self unless end_as("finished", now, **counts)

      source.update(last_read_at: now)
      source.recover(now)
      source.rest(now)
      source.settle_after(self)
      source.keep_one_question(self)
      source.readings_dataset.clear_quiet(now)
      self
    end
end
