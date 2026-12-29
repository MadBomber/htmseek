# One reading of a source: what it had, what was new
class Reading < HtmseekRecord
  include Held
  include Counts
  include Ending

  many_to_one :source

  states :queued, :running, :finished, :failed

  dataset_module do
    def going_on = where(state: %w[queued running])

    def over     = where(state: %w[finished failed])

    # A later incomplete listing need not include everything a complete one missed.
    # Within each kind, the latest confirmation covers what is still missing.
    def confirmed_losses
      reading = Sequel[:htmseek_readings]
      unseen  = Listing.where(source_id: reading[:source_id], gone_at: nil).where { last_seen_at < reading[:created_at] }
      finished.where(decision: "gone").where(unseen.exists).distinct(:source_id, :complete).order(:source_id, :complete, Sequel.desc(:id))
    end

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

  # @return [ActiveSupport::Duration] after which somebody looks whether the job of a reading is still there
  def self.lost_after = Htmseek::Settings.get("core", "reading_lost_minutes").minutes

  def open? = queued? || running?

  # Does what follows from what the source lists: what is new is stored, what has
  # changed is read again, and what is gone is kept or forgotten, as the settings
  # of the source say. Htmseek::Reading::Plan tells which is which.
  #
  # @param listing [Htmseek::Listing]
  # @param reader [Htmseek::Source] fetches what the listing does not bring
  # @return [self]
  # @raise [Htmseek::Unavailable] the source went away. What was stored until then stays, nothing is taken for
  #   gone, and the source is tried again soon, see Source::Failing
  def take(listing, reader: source.reader)
    self.read_with ||= source.looks_for
    taking = Taking.fetch(self, listing, reader:)
    return refresh unless taking && self.class.failed.where(id:).empty? # it was given up while the source did not answer

    finish(**taking.call)
  rescue Htmseek::Unavailable
    @broke_off = true
    raise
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
end
