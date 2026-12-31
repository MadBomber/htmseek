# Does what the plan of a reading says. The documents are asked for and stored a part
# at a time (Reading::Batches). What follows from the listing as a whole comes when all
# were asked for: what is listed, what comes back, and what is gone. What is written can
# be done again: a reading that breaks off is made good by the next.
class Reading::Taking
  # Asks the source for what it did not bring with the listing, and stores it as it comes.
  # What is gone by then is lost, also when the listing is not complete, but not if too
  # much is missing altogether.
  #
  # @param reading [Reading]
  # @param listing [Htmseek::Listing]
  # @param reader [Htmseek::Source]
  # @return [Reading::Taking, nil] nil when the reading was given up meanwhile
  # @raise [Htmseek::Unavailable] what was stored until then stays, and nothing is taken for gone
  def self.fetch(reading, listing, reader:, now: Time.current)
    source   = reading.source
    refusals = Reading::Refusals.new(source, source.asks_with(reading.read_with), now:)
    before   = Reading::Found::Before.new(known: reading.known, refusals:, wary: source.wary_of?(reading), now:)
    batches  = Reading::Batches.new(reading, refusals)
    catch(:given_up) do
      found = Reading::Found.ask(source, listing, reader:, before:) { |plan, arrivals, entries| batches.store(plan, arrivals, entries) }
      return new(source, found, refusals, batches)
    end
    nil
  end

  # @param source [Source]
  # @param found [Reading::Found]
  # @param refusals [Reading::Refusals] of the source
  # @param batches [Reading::Batches] that have stored what arrived
  def initialize(source, found, refusals, batches)
    @source   = source
    @found    = found
    @plan     = found.plan
    @refusals = refusals
    @batches  = batches
  end

  # @return [Hash] what the reading came to, as the columns of its row
  def call
    store.alone { note }
    bring_back
    gone = Reading::Losses.new(@source).call(ids(@plan.gone).values)
    remember
    { **@found.counts, added: @batches.added, changed: @batches.changed, gone:, held: @plan.held, complete: @found.complete,
      error: @found.problems.first&.then { Reading.short(it) } }
  end

  private
    def store = Htmseek::Memory::Store.new(@source.collection)

    # Writes down what is listed now. A document has its new stamp when its text
    # was compared with what is stored: a changed one got it when it was asked for.
    # For one that was forgotten it is in a later reading, when it is back:
    # until then it is still taken for changed. One that is not asked for keeps its old one.
    # The note of an entry is written with its stamp.
    def note
      before = @source.listings_dataset.select_hash(:document_id, %i[stamp gone_at])
      later  = (@plan.changed + @plan.returned).map(&:key) + @source.candidates.kept_away.select_map(:key)
      stamps = [ *@plan.new, *@plan.again, *@plan.seen ].to_h { [ it.key, it.stamp ] }.except(*later)
      notes  = @plan.seen.to_h { [ it.key, it.note ] }.except(*later)
      listed = ids(@found.listed)
      now    = listed.to_h { |key, id| [ id, stamps.fetch(key) { before[id]&.first } ] }
      Listing.note(@source.id, now, notes: listed.to_h { |key, id| [ id, notes[key] ] })
      store.annotate(now.keys - before.reject { |_, (_, gone_at)| gone_at }.keys) # they have one more source
    end

    # @return [Hash{String => Integer}] key => number of the document
    def ids(keys) = @source.candidates.where(key: keys).select_hash(:key, :id)

    # What a source had forgotten, and no person since
    def bring_back
      @source.candidates.dropped.where(key: @found.returned).all.each { store.restore(it, by: @source.signature) }
    end

    # When documents were asked for, and what brought none, so that it is not asked for at every reading
    def remember
      @source.listings_dataset.where(document_id: ids(@found.asked).values).update(asked_at: Time.current)
      @refusals.settle(@found.troubles, @found.keeps)
    end
end
