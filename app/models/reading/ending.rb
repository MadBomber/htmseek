# How a reading ends, and when it must
module Reading::Ending
  # The source could not be read
  #
  # @return [self]
  def fail_with(message) = end_with(message) { |now| source.note_failure(now) }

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
    # @yieldparam now [Time] unless its source was removed
    def end_with(message)
      now = Time.current
      update(state: "failed", error: self.class.short(message), finished_at: now)
      if source
        yield now
        source.readings_dataset.clear_quiet(now)
      end
      self
    end

    # @return [self]
    def finish(**counts)
      now = Time.current
      update(**counts, state: "finished", finished_at: now)
      source.update(last_read_at: now)
      source.recover(now)
      source.rest(now)
      source.settle_after(self)
      source.keep_one_question(self)
      source.readings_dataset.clear_quiet(now)
      self
    end
end
