# Takes for gone what a reading missed, after a person has said that it is. There may be
# thousands, and each takes a while in the memory, so nobody waits for it on a page.
class ForgetLossesJob < CollectionJob
  queue_as :readings

  # @param _collection_id [Integer]
  # @param reading_id [Integer]
  # @return [Integer, nil] how many; nil when the source was removed
  def perform(_collection_id, reading_id)
    Reading.first(id: reading_id, source_id: collection.sources_dataset.select(:id))&.lose_missing
  end

  # @return [Hash] see CollectionJob
  def notes = { **super, about: { readings: arguments.last(1) } }
end
