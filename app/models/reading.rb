# One reading of a source: what it had, what was new
class Reading < HtmseekRecord
  many_to_one :source

  states :queued, :running, :finished, :failed

  dataset_module do
    def going_on = where(state: %w[queued running])
  end

  # After a restart: nobody reads these any more
  def self.release_interrupted = running.all.each { it.fail_with("Interrupted by a restart") }

  def open? = queued? || running?

  # @return [Integer] documents it listed that the collection had already
  def present = found - added - left_over

  # Takes note of what the source lists. A document that is known already, from
  # this source or another, is not imported again; of the rest, as many as the
  # source allows begin to wait.
  #
  # @param listing [Htmseek::Listing]
  # @param reader [Htmseek::Source] fetches what the listing does not bring
  # @return [self]
  def take(listing, reader: source.reader)
    plan  = Htmseek::Reading::Plan.for(listing:, known: known, limit: source.limit)
    fresh = plan.new
    given = fresh.map { it.document || reader.fetch(it) } # before the transaction: it may take a while
    db.transaction do
      fresh.zip(given).each { |entry, document| Document.receive(source, entry.key, document) }
      note(plan)
      finish(found: listing.entries.size, added: fresh.size, left_over: plan.left_over.size)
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

    def finish(**counts)
      now = Time.current
      update(**counts, state: "finished", error: nil, finished_at: now)
      source.update(last_read_at: now)
    end
end
