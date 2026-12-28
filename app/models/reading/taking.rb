# Does what the plan of a reading says. Everything is asked of the source before
# anything is written, and what is written can be done again: a reading that
# breaks off is made good by the next.
class Reading::Taking
  # Asks the source for what it did not bring with the listing. What is gone by
  # then counts as if it had not been listed: it is lost only if the listing is
  # complete, and not if too much is missing altogether.
  #
  # @param source [Source]
  # @param listing [Htmseek::Listing]
  # @param known [Array<Htmseek::Reading::Known>]
  # @param reader [Htmseek::Source]
  # @return [Reading::Taking]
  # @raise [Htmseek::Unavailable]
  def self.fetch(source, listing:, known:, reader:)
    plan     = Htmseek::Reading::Plan.for(listing:, known:, limit: source.limit)
    arrivals = Reading::Arrivals.new(plan.new + plan.changed).fetch(reader)
    there    = listing.with(entries: listing.entries.reject { arrivals.gone.include?(it.key) })
    new(source, plan, arrivals, Htmseek::Reading::Plan.for(listing: there, known:, limit: 0))
  end

  # @param source [Source]
  # @param plan [Htmseek::Reading::Plan]
  # @param arrivals [Reading::Arrivals] that are fetched
  # @param losses [Htmseek::Reading::Plan] of which gone and held count
  def initialize(source, plan, arrivals, losses)
    @source   = source
    @plan     = plan
    @arrivals = arrivals
    @losses   = losses
  end

  # @return [Hash] what the reading came to, as the columns of its row
  def call
    added = store.alone { receive.tap { note } }
    bring_back
    changed   = revise
    left_over = @plan.left_over.size
    { found: listed.size + left_over, added:, changed:, gone: lose, left_over:, held: @losses.held, **trouble }
  end

  private
    def store = Htmseek::Memory::Store.new(@source.collection)

    # @return [Integer]
    def receive = @arrivals.store(@plan.new) { |entry, given| Document.receive(@source, entry.key, given) }

    # Writes down what is listed now. A document has its new stamp when its text
    # was compared with what is stored. For a changed one that is later in this
    # reading. For one that was forgotten it is in a later reading, when it is back:
    # until then it is still taken for changed.
    def note
      before = @source.listings_dataset.select_hash(:document_id, %i[stamp gone_at])
      later  = (@plan.changed + @plan.returned).map(&:key) + @source.candidates.kept_away.select_map(:key)
      stamps = [ *@plan.new, *@plan.seen ].to_h { [ it.key, it.stamp ] }.except(*later)
      now    = ids(listed).to_h { |key, id| [ id, stamps.fetch(key) { before[id]&.first } ] }
      Listing.note(@source.id, now)
      store.annotate(now.keys - before.reject { |_, (_, gone_at)| gone_at }.keys) # they have one more source
    end

    # @return [Array<String>] keys of all that is there, but for what was gone when it was asked for
    def listed = [ *@plan.new, *@plan.changed, *@plan.seen ].map(&:key) - @arrivals.gone

    # @return [Hash{String => Integer}] key => number of the document
    def ids(keys) = @source.candidates.where(key: keys).select_hash(:key, :id)

    # What a source had forgotten, and no person since
    def bring_back
      @source.candidates.dropped.where(key: @plan.returned.map(&:key) - @arrivals.gone).all.each { store.restore(it, by: @source.signature) }
    end

    # @return [Integer] documents that have another text now
    def revise
      entries  = @plan.changed
      numbers  = ids(entries.map(&:key))
      replaces = @source.policy("when_changed") == "replace"
      @arrivals.store(entries) do |entry, given|
        id = numbers[entry.key] or next # removed meanwhile
        store.revise(Document[id], given, replaces:).tap { @source.listings_dataset.where(document_id: id).update(stamp: entry.stamp) }
      end
    end

    # @return [Integer]
    def lose = Reading::Losses.new(@source).call(ids(@losses.gone).values)

    # @return [Hash]
    def trouble
      problems = @arrivals.problems
      { failed: problems.size, error: problems.first&.then { Reading.short(it) } }
    end
end
