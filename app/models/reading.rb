# One reading of a source: what it had, what was new
class Reading < HtmseekRecord
  include Held

  many_to_one :source

  states :queued, :running, :finished, :failed

  dataset_module do
    def going_on = where(state: %w[queued running])

    # That found nothing to tell: a source that is read every five minutes has 288 of them a day
    def quiet = finished.where(held: false, added: 0, changed: 0, gone: 0, failed: 0)

    # Of one source. The last one that came to an end stays, as it says how things are
    #
    # @return [Integer] how many were cleared
    def clear_quiet(now = Time.current)
      yesterday = now - 1.day
      last      = finished.unordered.max(:id)
      unordered.quiet.where { finished_at < yesterday }.where { id < last }.delete
    end
  end

  class << self
    # @return [ActiveSupport::Duration] after which the job of a reading does not come any more
    def lost_after = Htmseek::Settings.get("core", "reading_lost_minutes").minutes

    # After a restart: nobody reads these any more
    def release_interrupted = running.all.each { it.fail_with("Interrupted by a restart") }

    # Those whose job never came: it could not be stored, or somebody deleted it.
    # Until they are over, their source is not read.
    def release_lost(now = Time.current)
      since = now - lost_after # outside the block, where a bare name is a column
      queued.where { created_at < since }.all.each { it.fail_with("The job that should read it never came") }
    end
  end

  def open? = queued? || running?

  # @return [Integer] documents it listed that the collection had already
  def present = found - added - left_over - failed - skipped

  # @return [Boolean] whether there is something for the import to do
  def brought_work? = added.positive? || changed.positive?

  # @return [Hash{Symbol => Integer}] what is only worth a word when there is any
  def leftovers = values.slice(:changed, :gone, :left_over, :skipped, :failed).select { |_, count| count.to_i.positive? }

  # Does what follows from what the source lists: what is new is stored, what has
  # changed is read again, and what is gone is kept or forgotten, as the settings
  # of the source say. Htmseek::Reading::Plan tells which is which.
  #
  # @param listing [Htmseek::Listing]
  # @param reader [Htmseek::Source] fetches what the listing does not bring
  # @return [self]
  # @raise [Htmseek::Unavailable] then nothing was written
  def take(listing, reader: source.reader)
    finish(**Taking.fetch(source, listing:, known:, reader:).call)
  end

  # Lets its job go on, if it still waits for that. A source is read once at a
  # time: what two readings find would contradict each other.
  #
  # @return [Boolean] false when it was given up meanwhile, or another is going on
  def start
    db.transaction do
      next false unless Source.where(id: source_id).for_update.first # it was removed
      next false if other_running? && fail_with("Another reading of this source was going on")

      started = this.where(state: "queued").update(state: "running") == 1
      refresh
      started
    end
  end

  def fail_with(message)
    now = Time.current
    source&.rest(now)
    update(state: "failed", error: self.class.short(message), finished_at: now)
  end

  # @return [Array<Htmseek::Reading::Known>] the documents of the collection that the source could mean
  def known
    stamps = source.listings_dataset.select_hash(:document_id, %i[stamp gone_at])
    source.candidates.select_map(%i[id key forgotten_by]).map do |id, key, forgotten_by|
      stamp, gone_at = stamps[id]
      Htmseek::Reading::Known.new(key:, stamp:, listed: stamps.key?(id), gone: !gone_at.nil?, forgotten_by:)
    end
  end

  private
    def other_running? = queued? && !Reading.running.where(source_id:).exclude(id:).empty?

    # @return [self]
    def finish(**counts)
      now = Time.current
      source.update(last_read_at: now)
      source.rest(now)
      update(**counts, state: "finished", finished_at: now).tap { source.readings_dataset.clear_quiet(now) }
    end
end
