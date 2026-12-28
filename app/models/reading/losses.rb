# Documents that a source no longer has. What becomes of them is a setting of the
# source: they are kept, or forgotten if no other source lists them either.
class Reading::Losses
  # @param source [Source]
  def initialize(source)
    @source = source
    @store  = Htmseek::Memory::Store.new(source.collection)
  end

  # @param document_ids [Array<Integer>]
  # @return [Integer] how many of them the source had until now
  def call(document_ids)
    lost = @source.listings_dataset.where(document_id: document_ids, gone_at: nil)
    return 0 if lost.empty?

    # One change at a time: of two sources that lose the same document at once, the second one sees that it was the last
    @store.change do
      ids = lost.select_map(:document_id)
      forget(ids) if @source.policy("when_deleted") == "forget"
      lost.update(gone_at: Time.current).tap { @store.annotate(ids) } # they have one source less
    end
  end

  private
    # What a person forgot stays theirs, and is not brought back
    def forget(ids)
      elsewhere = Listing.where(document_id: ids, gone_at: nil).exclude(source_id: @source.id).select(:document_id)
      Document.live.where(id: ids).exclude(id: elsewhere).all.each { @store.forget(it, by: @source.signature) }
    end
end
