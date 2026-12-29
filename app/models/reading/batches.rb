# Stores what a reading is given a part at a time, so that what is done stays done when
# the source goes away or the job dies: the documents of the part, their listings, when
# they were asked for, what brought none, and the numbers of the reading. HTM's lock is
# held while a part is stored, and never while the source is asked.
class Reading::Batches
  # @return [Integer] documents that are new, and those that have another text, until now
  attr_reader :added, :changed

  # @param reading [Reading]
  # @param refusals [Reading::Refusals] of its source
  def initialize(reading, refusals)
    @reading  = reading
    @refusals = refusals
    @source   = reading.source
    @store    = Htmseek::Memory::Store.new(@source.collection)
    @added    = @changed = 0
  end

  # @param plan [Htmseek::Reading::Plan]
  # @param arrivals [Reading::Arrivals]
  # @param entries [Array<Htmseek::Entry>] that were asked for last
  # @return [void]
  # @throw :given_up when the reading is over meanwhile: one that comes back later writes nothing
  def store(plan, arrivals, entries)
    throw :given_up if @reading.this.going_on.empty?

    @known ||= plan.changed.to_set(&:key)
    known, fresh = entries.partition { @known.include?(it.key) }
    @added   += receive(arrivals, fresh)
    @changed += revise(arrivals, known)
    remember(arrivals, entries)
    @reading.this.update(added: @added, changed: @changed)
  end

  private
    # One change for the part, so that a job that dies leaves no document without its text or its listing.
    # Another source may have brought some of them while this one was asked: they are listed when all is.
    #
    # @return [Integer] how many are new
    def receive(arrivals, entries)
      entries = entries.select { arrivals.document(it) }
      return 0 if entries.empty?

      @store.alone { Reading.db.transaction(savepoint: true) { receive_new(arrivals, entries) } } # whole or not at all, also inside another change
    end

    def receive_new(arrivals, entries)
      here  = ids(entries)
      fresh = entries.reject { here.key?(it.key) }
      arrivals.store(fresh) { |entry, given| Document.receive(@source, entry.key, given) }.tap { list(arrivals, fresh) }
    end

    # @param entries [Array<Htmseek::Entry>] of which those are listed that have a document now
    def list(arrivals, entries)
      numbers = ids(entries)
      stored  = entries.select { numbers.key?(it.key) }
      Listing.note(@source.id, stored.to_h { [ numbers[it.key], it.stamp ] }, notes: stored.to_h { [ numbers[it.key], note_of(it, arrivals.document(it)) ] })
    end

    # A document has its new stamp, and its note, once its text was compared with what is stored. One that
    # its source calls unchanged is not compared.
    #
    # @return [Integer] documents that have another text now
    def revise(arrivals, entries)
      numbers  = ids(entries)
      replaces = @source.policy("when_changed") == "replace"
      arrivals.store(entries) do |entry, given|
        id = numbers[entry.key] or next # removed meanwhile
        another = given != Htmseek::UNCHANGED && @store.revise(Document[id], given, replaces:)
        Listing.stamp(@source.id, id, entry.stamp, note_of(entry, given), fetched: given != Htmseek::UNCHANGED)
        another
      end
    end

    # When they were asked for, and what brought no document, so that it is not asked for at every reading
    def remember(arrivals, entries)
      asked = entries.select { arrivals.asked?(it) }
      @source.listings_dataset.where(document_id: ids(asked).values).update(asked_at: Time.current)
      @refusals.note(arrivals.troubles.slice(*asked))
    end

    # @param given [Htmseek::Document, Symbol]
    # @return [Object, nil] what the document says comes before what its entry does
    def note_of(entry, given) = (given.note if given.is_a?(Htmseek::Document)) || entry.note

    # @return [Hash{String => Integer}] key => number of the document
    def ids(entries) = @source.candidates.where(key: entries.map(&:key)).select_hash(:key, :id)
end
