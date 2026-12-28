# One reading of a source: what it had, what was new
class Reading < HtmseekRecord
  include Held
  include Counts

  many_to_one :source

  states :queued, :running, :finished, :failed

  dataset_module do
    def going_on = where(state: %w[queued running])

    def over     = where(state: %w[finished failed])

    # That found nothing to tell, or could not be read: a source that is read every five minutes has 288 of them a day
    def quiet = finished.where(held: false, added: 0, changed: 0, gone: 0, failed: 0).or(state: "failed")

    # Of one source. The last one that was finished stays, as it says how things are, and so does the last one of all
    #
    # @return [Integer] how many were cleared
    def clear_quiet(now = Time.current)
      yesterday = now - 1.day
      last      = [ finished, over ].filter_map { it.unordered.max(:id) }
      unordered.where(id: unordered.quiet.select(:id)).where { finished_at < yesterday }.exclude(id: last).delete
    end
  end

  extend Lost

  def open? = queued? || running?

  # Does what follows from what the source lists: what is new is stored, what has
  # changed is read again, and what is gone is kept or forgotten, as the settings
  # of the source say. Htmseek::Reading::Plan tells which is which.
  #
  # @param listing [Htmseek::Listing]
  # @param reader [Htmseek::Source] fetches what the listing does not bring
  # @return [self]
  # @raise [Htmseek::Unavailable] then nothing was written
  def take(listing, reader: source.reader)
    self.read_with ||= source.looks_for
    taking = Taking.fetch(self, listing, reader:)
    return refresh unless self.class.failed.where(id:).empty? # it was given up while the source did not answer

    finish(**taking.call)
  end

  # Lets its job go on, if it still waits for that. A source is read once at a
  # time: what two readings find would contradict each other.
  #
  # @return [Boolean] false when it was given up meanwhile, or another is going on. What it is read with is noted
  #   before the source is asked: what somebody changes from then on is for the next reading
  def start
    db.transaction do
      next false unless Source.where(id: source_id).for_update.first # it was removed
      next false if other_running? && break_off("Another reading of this source was going on")

      started = this.where(state: "queued").update(state: "running", started_at: Time.current, read_with: source.looks_for) == 1
      refresh
      started
    end
  end

  # The source could not be read
  #
  # @return [self]
  def fail_with(message, now: Time.current)
    end_with(message, now) { it.note_failure(now) }
  end

  # The same, when that is no fault of the source
  #
  # @return [self]
  def break_off(message, now: Time.current)
    end_with(message, now) { it.rest(now) }
  end

  # @return [ActiveSupport::Duration] that it may take, from the time when its job began it
  def patience = Budget::TIMES * Htmseek::Settings.section(source.kind, source:).fetch("reading_minutes", 60).minutes

  # @param now [Time]
  # @return [Boolean]
  def overdue?(now) = !started_at.nil? && now >= started_at + patience

  # @return [Boolean] whether it left nothing open: it asked for everything, all of it answered, and nothing was missing
  def settled? = !held && left_over.zero? && failed.zero? && source.refusals_dataset.where(what: "doubt").empty?

  # @return [Array<Htmseek::Reading::Known>] the documents of the collection that the source could mean
  def known
    stamps = source.listings_dataset.select_hash(:document_id, %i[stamp gone_at asked_at])
    source.candidates.select_map(%i[id key forgotten_by]).map do |id, key, forgotten_by|
      stamp, gone_at, asked_at = stamps[id]
      Htmseek::Reading::Known.new(key:, stamp:, listed: stamps.key?(id), gone: !gone_at.nil?, forgotten_by:, asked_at:)
    end
  end

  private
    def other_running? = queued? && !Reading.running.where(source_id:).exclude(id:).empty?

    # @yieldparam source [Source] unless it was removed
    def end_with(message, now)
      update(state: "failed", error: self.class.short(message), finished_at: now)
      source&.tap { yield it }&.readings_dataset&.clear_quiet(now)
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
