# Begins to read a source, or notes why it could not
module Source::Beginning
  # Starts reading it, unless that is going on already or its plugin is gone. When a person
  # wants it, what went wrong before does not count any more.
  #
  # @param trigger [String] "schedule" or "manual"
  # @return [Reading, nil]
  def check(trigger: "schedule")
    return unless installed?

    recover if trigger == "manual"
    db.transaction do
      lock!
      readings_dataset.going_on.first || begin_reading(trigger)
    end
  end

  # The same, for the schedule: what is wrong with one source keeps no other from being read
  #
  # @return [void]
  def check_in_turn
    check
  rescue StandardError => e
    not_begun(e) { add_reading({}) }
  end

  private
    # @return [Reading]
    def begin_reading(trigger)
      update(next_read_at: interval.minutes.from_now)
      reading = add_reading(trigger:)
      return reading.fail_with(Reading::Hanging::ADVICE) if Reading::Hanging.in?(self)

      self.class.after_commit { send_for(reading) }
      reading
    end

    # The queue is another database, which may not take the job. Then the reading
    # is over, or the source could not be read any more.
    def send_for(reading)
      ReadSourceJob.perform_later(collection_id, reading.id) or raise ActiveJob::EnqueueError, "the queue did not take the job"
    rescue StandardError => e
      not_begun(e) { reading }
    end

    # Its next time is an interval later, or the schedule would try it every minute
    #
    # @param error [StandardError]
    # @yieldreturn [Reading] that is over with it
    def not_begun(error)
      report = ErrorReport.new(error)
      complain("is not read: #{report.summary}")
      yield.fail_with("It could not be begun: #{report.first_line}")
    rescue StandardError => e
      complain("could not note that: #{ErrorReport.new(e).summary}")
    end

    def complain(message) = Rails.logger.error("Source #{id} #{message}")
end
