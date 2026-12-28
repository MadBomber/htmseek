# Does what the plan of a reading says. Everything is asked of the source before
# anything is written, and what is written can be done again: a reading that
# breaks off is made good by the next.
class Reading::Taking
  # Asks the source for what it did not bring with the listing. What is gone by
  # then is lost, also when the listing is not complete, but not if too much is
  # missing altogether.
  #
  # @param reading [Reading]
  # @param listing [Htmseek::Listing]
  # @param reader [Htmseek::Source]
  # @return [Reading::Taking]
  # @raise [Htmseek::Unavailable]
  def self.fetch(reading, listing, reader:, now: Time.current)
    source   = reading.source
    refusals = Reading::Refusals.new(source, source.asks_with(reading.read_with), now:)
    before   = Reading::Found::Before.new(known: reading.known, refusals:, wary: source.wary_of?(reading), now:)
    new(source, Reading::Found.ask(source, listing, reader:, before:), refusals)
  end

  # @param source [Source]
  # @param found [Reading::Found]
  # @param refusals [Reading::Refusals] of the source
  def initialize(source, found, refusals)
    @source   = source
    @found    = found
    @plan     = found.plan
    @refusals = refusals
  end

  # @return [Hash] what the reading came to, as the columns of its row
  def call
    added = store.alone { receive.tap { note } }
    bring_back
    changed = revise
    gone    = Reading::Losses.new(@source).call(ids(@plan.gone).values)
    remember
    { **@found.counts, added:, changed:, gone:, held: @plan.held, complete: @found.complete, error: @found.problems.first&.then { Reading.short(it) } }
  end

  private
    def store = Htmseek::Memory::Store.new(@source.collection)

    # Another source may have brought some of them while this one was asked
    #
    # @return [Integer]
    def receive
      wanted = @plan.new + @plan.again
      here   = ids(wanted.map(&:key))
      @found.arrivals.store(wanted.reject { here.key?(it.key) }) { |entry, given| Document.receive(@source, entry.key, given) }
    end

    # Writes down what is listed now. A document has its new stamp when its text
    # was compared with what is stored. For a changed one that is later in this
    # reading. For one that was forgotten it is in a later reading, when it is back:
    # until then it is still taken for changed. One that is not asked for keeps its old one.
    def note
      before = @source.listings_dataset.select_hash(:document_id, %i[stamp gone_at])
      later  = (@plan.changed + @plan.returned).map(&:key) + @source.candidates.kept_away.select_map(:key)
      stamps = [ *@plan.new, *@plan.again, *@plan.seen ].to_h { [ it.key, it.stamp ] }.except(*later)
      now    = ids(@found.listed).to_h { |key, id| [ id, stamps.fetch(key) { before[id]&.first } ] }
      Listing.note(@source.id, now)
      store.annotate(now.keys - before.reject { |_, (_, gone_at)| gone_at }.keys) # they have one more source
    end

    # @return [Hash{String => Integer}] key => number of the document
    def ids(keys) = @source.candidates.where(key: keys).select_hash(:key, :id)

    # What a source had forgotten, and no person since
    def bring_back
      @source.candidates.dropped.where(key: @found.returned).all.each { store.restore(it, by: @source.signature) }
    end

    # @return [Integer] documents that have another text now
    def revise
      entries  = @plan.changed
      numbers  = ids(entries.map(&:key))
      replaces = @source.policy("when_changed") == "replace"
      @found.arrivals.store(entries) do |entry, given|
        id = numbers[entry.key] or next # removed meanwhile
        store.revise(Document[id], given, replaces:).tap { @source.listings_dataset.where(document_id: id).update(stamp: entry.stamp) }
      end
    end

    # When documents were asked for, and what brought none, so that it is not asked for at every reading
    def remember
      @source.listings_dataset.where(document_id: ids(@found.asked).values).update(asked_at: Time.current)
      @refusals.settle(@found.troubles, @found.keeps)
    end
end
