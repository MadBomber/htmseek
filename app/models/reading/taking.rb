# Does what the plan of a reading says. Everything is asked of the source before
# anything is written, and what is written can be done again: a reading that
# breaks off is made good by the next.
class Reading::Taking
  # @param source [Source]
  # @param plan [Htmseek::Reading::Plan]
  def initialize(source, plan)
    @source  = source
    @plan    = plan
    @new     = Reading::Arrivals.new(plan.new)
    @changed = Reading::Arrivals.new(plan.changed)
  end

  # @param reader [Htmseek::Source]
  # @return [self]
  # @raise [Htmseek::Unavailable]
  def fetch(reader)
    [ @new, @changed ].each { it.fetch(reader) }
    self
  end

  # @return [Hash] what the reading came to, as the columns of its row
  def call
    added = Reading.db.transaction { receive.tap { note } }
    bring_back
    changed = revise
    { added:, changed:, gone: lose, left_over: @plan.left_over.size, held: @plan.held, **trouble }
  end

  # @return [Integer] documents that were listed, but were gone when they were asked for
  def vanished = @new.gone.size + @changed.gone.size

  private
    def store = Htmseek::Memory::Store.new(@source.collection)

    # @return [Integer]
    def receive = @new.store { |entry, given| Document.receive(@source, entry.key, given) }

    # Writes down what is listed now. A document has its new stamp when its text
    # was compared with what is stored. For a changed one that is later in this
    # reading. For one that was forgotten it is in a later reading, when it is back:
    # until then it is still taken for changed.
    def note
      before = @source.listings_dataset.select_hash(:document_id, :stamp)
      later  = (@plan.changed + @plan.returned).map(&:key) + @source.candidates.kept_away.select_map(:key)
      now    = ids(listed).to_h { |key, id| [ id, later.include?(key) ? before[id] : stamps[key] ] }
      Listing.note(@source.id, now)
      store.annotate(now.keys - before.keys) # they have one more source
    end

    # @return [Array<String>] keys of all that is there, but for what was gone when it was asked for
    def listed = [ *@plan.new, *@plan.changed, *@plan.seen ].map(&:key) - @changed.gone

    # @return [Hash{String => String, nil}]
    def stamps = @stamps ||= [ *@plan.new, *@plan.seen ].to_h { [ it.key, it.stamp ] }

    # @return [Hash{String => Integer}] key => number of the document
    def ids(keys) = @source.candidates.where(key: keys).select_hash(:key, :id)

    # What a source had forgotten, and no person since
    def bring_back
      @source.candidates.dropped.where(key: @plan.returned.map(&:key) - @changed.gone).all.each { store.restore(it) }
    end

    # @return [Integer] documents that have another text now
    def revise
      numbers  = ids(@plan.changed.map(&:key))
      replaces = @source.policy("when_changed") == "replace"
      @changed.store do |entry, given|
        id = numbers[entry.key] or next # removed meanwhile
        store.revise(Document[id], given, replaces:).tap { @source.listings_dataset.where(document_id: id).update(stamp: entry.stamp) }
      end
    end

    # @return [Integer]
    def lose = Reading::Losses.new(@source).call(ids(@plan.gone + @changed.gone).values)

    # @return [Hash]
    def trouble
      problems = @new.problems + @changed.problems
      { failed: problems.size, error: problems.first&.then { Reading.short(it) } }
    end
end
