# Documents that a source no longer has. What becomes of them is a setting of the
# source: they are kept, or forgotten if no other source lists them either.
class Reading::Losses
  SLICE = 10 # documents in one change of the memory, which takes a few seconds then: thousands at once would keep everybody else from it for minutes

  # @param source [Source]
  # @param slice [Integer]
  def initialize(source, slice: SLICE)
    @source = source
    @slice  = slice
    @store  = Htmseek::Memory::Store.new(source.collection)
  end

  # A part at a time, and what is lost already is left alone: it can be done again after it broke off.
  # That may take minutes, and readings go on meanwhile. So each part asks anew which of its documents
  # are still among the listings that are meant, within the change of the memory that loses them.
  #
  # @param document_ids [Array<Integer>]
  # @param among [Sequel::Dataset] listings of the source that may be lost
  # @param go_on [#call] asked before each part; false: the rest is left
  # @yieldparam count [Integer] of each part, once it is lost
  # @return [Integer] how many of them the source had until now
  def call(document_ids, among: @source.listings_dataset, go_on: -> { true })
    total = 0
    document_ids.each_slice(@slice) do |ids|
      break unless go_on.call

      count  = lose(among.where(document_id: ids))
      total += count
      yield count if block_given?
    end
    total
  end

  private
    # @param listings [Sequel::Dataset]
    # @return [Integer]
    def lose(listings)
      lost = listings.where(gone_at: nil)
      return 0 if lost.empty?

      # One change at a time: of two sources that lose the same document at once, the second one sees that it was the last
      @store.change do
        ids = lost.select_map(:document_id)
        forget(ids) if @source.policy("when_deleted") == "forget"
        lost.update(gone_at: Time.current).tap { @store.annotate(ids) } # they have one source less
      end
    end

    # What a person forgot stays theirs, and is not brought back
    def forget(ids)
      elsewhere = Listing.where(document_id: ids, gone_at: nil).exclude(source_id: @source.id).select(:document_id)
      Document.live.where(id: ids).exclude(id: elsewhere).all.each { @store.forget(it, by: @source.signature) }
    end
end
