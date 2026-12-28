# Documents with the same text as one before them. They are one memory, which a search
# knows as the first of them (Htmseek::Memory::Holding): it finds fewer than there are.
class Pipeline::Twins
  # @param collection [Collection]
  def initialize(collection) = @collection = collection

  # @return [Hash{Integer => Integer}] number of a source => how many of its documents are found as another one
  def by_source
    Listing.where(gone_at: nil, document_id: later).group_and_count(:source_id).as_hash(:source_id, :count)
  end

  private
    # @return [Sequel::Dataset] numbers of the documents none of whose memories is theirs
    def later
      current = Htmseek::Memory::Holding.current.where(document_id: @collection.documents_dataset.select(:id))
      ranked  = current.select(:document_id, Sequel.function(:min, :document_id).over(partition: :node_id).as(:first))
      ranked.from_self.group(:document_id).having { bool_and(first < document_id) }.select(:document_id)
    end
end
