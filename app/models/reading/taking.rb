# Does what the plan of a reading says. Everything is asked of the source before
# anything is written, and what is written can be done again: a reading that
# breaks off is made good by the next.
class Reading::Taking
  # Asks the source for what it did not bring with the listing. What is gone by
  # then is lost, also when the listing is not complete, but not if too much is
  # missing altogether.
  #
  # @param source [Source]
  # @param listing [Htmseek::Listing]
  # @param known [Array<Htmseek::Reading::Known>]
  # @param reader [Htmseek::Source]
  # @return [Reading::Taking]
  # @raise [Htmseek::Unavailable]
  def self.fetch(source, listing:, known:, reader:, now: Time.current)
    odd      = Reading::OddEntries.new(listing)
    refusals = Reading::Refusals.new(source, now:)
    plan     = Htmseek::Reading::Plan.for(listing: odd.listing, known:, limit: source.limit, refused: refusals.all, now:)
    arrivals = Reading::Arrivals.new(plan.new + plan.changed).fetch(reader)
    losses   = Htmseek::Reading::Plan.losses(odd.listing, known, arrivals.gone)
    new(source, plan: plan.with(**losses.to_h), arrivals:, odd:, refusals:)
  end

  # @param source [Source]
  # @param plan [Htmseek::Reading::Plan] with what is lost now that all was asked for
  # @param arrivals [Reading::Arrivals] that are fetched
  # @param odd [Reading::OddEntries]
  # @param refusals [Reading::Refusals] of the source
  def initialize(source, plan:, arrivals:, odd:, refusals:)
    @source   = source
    @plan     = plan
    @arrivals = arrivals
    @odd      = odd
    @refusals = refusals
  end

  # @return [Hash] what the reading came to, as the columns of its row
  def call
    added = store.alone { receive.tap { note } }
    bring_back
    changed   = revise
    left_over = @plan.left_over.size
    lost      = lose
    remember
    { found: listed.size + left_over, added:, changed:, gone: lost, left_over:, held: @plan.held, complete: @odd.listing.complete, **trouble }
  end

  private
    def store = Htmseek::Memory::Store.new(@source.collection)

    # Another source may have brought some of them while this one was asked
    #
    # @return [Integer]
    def receive
      here = ids(@plan.new.map(&:key))
      @arrivals.store(@plan.new) { |entry, given| here.exclude?(entry.key) && Document.receive(@source, entry.key, given) }
    end

    # Writes down what is listed now. A document has its new stamp when its text
    # was compared with what is stored. For a changed one that is later in this
    # reading. For one that was forgotten it is in a later reading, when it is back:
    # until then it is still taken for changed. One that is not asked for keeps its old one.
    def note
      before = @source.listings_dataset.select_hash(:document_id, %i[stamp gone_at])
      later  = (@plan.changed + @plan.returned).map(&:key) + @source.candidates.kept_away.select_map(:key)
      stamps = [ *@plan.new, *@plan.seen ].to_h { [ it.key, it.stamp ] }.except(*later)
      now    = ids(listed).to_h { |key, id| [ id, stamps.fetch(key) { before[id]&.first } ] }
      Listing.note(@source.id, now)
      store.annotate(now.keys - before.reject { |_, (_, gone_at)| gone_at }.keys) # they have one more source
    end

    # @return [Array<String>] keys of all that is there, but for what was gone when it was asked for
    def listed = [ *@plan.new, *@plan.changed, *@plan.seen, *@plan.refused, *@plan.doubtful ].map(&:key) - @arrivals.gone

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
    def lose = Reading::Losses.new(@source).call(ids(@plan.gone).values)

    # What brought no document, so that it is not asked for at every reading
    def remember
      listing  = @odd.listing
      doubts   = @plan.doubtful.to_h { [ it, [ "doubt", Reading.short(it.doubt) ] ] }
      waiting  = (@plan.refused + @plan.absent).map(&:key)
      keeps    = Reading::Refusals::Keeps.new(listed: listing.entries.map(&:key), waiting:, all_there: listing.complete && !@plan.held)
      @refusals.settle(@arrivals.troubles.merge(doubts), keeps)
    end

    # @return [Hash]
    def trouble
      problems = @arrivals.failures + @odd.problems.values
      skipped  = @arrivals.keys("skip").size + @plan.refused.size + @plan.doubtful.size - @odd.problems.size
      { failed: problems.size, skipped:, error: problems.first&.then { Reading.short(it) } }
    end
end
