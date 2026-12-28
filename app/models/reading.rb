# One reading of a source: what it had, what was new
class Reading < HtmseekRecord
  many_to_one :source

  states :queued, :running, :finished, :failed

  dataset_module do
    def going_on = where(state: %w[queued running])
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
  def present = found - added - left_over - failed

  # @return [Hash{Symbol => Integer}] what is only worth a word when there is any
  def leftovers = values.slice(:changed, :left_over, :failed).select { |_, count| count.to_i.positive? }

  # Takes note of what the source lists. A document that is known already, from
  # this source or another, is not imported again; of the rest, as many as the
  # source allows begin to wait. That others have changed is only counted, until
  # step 2.3 reads them again.
  #
  # @param listing [Htmseek::Listing]
  # @param reader [Htmseek::Source] fetches what the listing does not bring
  # @return [self]
  def take(listing, reader: source.reader)
    plan     = Htmseek::Reading::Plan.for(listing:, known: known, limit: source.limit)
    arrivals = Arrivals.new(plan.new).fetch(reader)
    db.transaction do
      added = arrivals.store(source)
      note(plan)
      finish(arrivals, found: listing.entries.size - arrivals.gone, added:, changed: plan.changed.size, left_over: plan.left_over.size)
    end
    self
  end

  def fail_with(message) = update(state: "failed", error: self.class.short(message), finished_at: Time.current)

  # @return [Array<Htmseek::Reading::Known>] the documents of the collection that the source could mean
  def known
    stamps = source.listings_dataset.select_hash(:document_id, %i[stamp gone_at])
    documents.select_map(%i[id key forgotten_by]).map do |id, key, forgotten_by|
      stamp, gone_at = stamps[id]
      Htmseek::Reading::Known.new(key:, stamp:, listed: stamps.key?(id), gone: !gone_at.nil?, forgotten_by:)
    end
  end

  private
    # @return [Sequel::Dataset]
    def documents
      own = source.plugin.about.key_scope == :source
      Document.where(collection_id: source.collection_id, kind: source.kind, scope_source_id: (source.id if own))
    end

    # The documents that are listed now. A changed one keeps the stamp it had, so
    # that it is still taken for changed when changes are read.
    #
    # @param plan [Htmseek::Reading::Plan]
    def note(plan)
      others  = plan.changed
      changed = others.map(&:key)
      entries = [ *plan.new, *others, *plan.seen ]
      stamps  = entries.to_h { [ it.key, it.stamp ] }
      ids     = documents.where(key: stamps.keys).select_hash(:key, :id)
      before  = source.listings_dataset.select_hash(:document_id, :stamp)
      Listing.note(source_id, ids.to_h { |key, id| [ id, changed.include?(key) ? before[id] : stamps[key] ] })
    end

    # @param arrivals [Reading::Arrivals]
    # @param counts [Hash]
    def finish(arrivals, **counts)
      now      = Time.current
      problems = arrivals.problems
      update(**counts, failed: problems.size, state: "finished", error: problems.first&.then { self.class.short(it) }, finished_at: now)
      source.update(last_read_at: now)
    end
end
