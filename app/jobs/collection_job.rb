# A job that works on one collection, the number of which is its first argument.
# Everything it does is within the collection; when that is gone, there is nothing to do.
class CollectionJob < ApplicationJob
  around_perform :within_collection

  # @return [Collection, nil]
  def collection = @collection ||= Collection[arguments.first]

  # @return [Hash] for the row of its run
  def notes = { collection_id: collection&.id }

  private
    def within_collection(&) = collection&.within(&)
end
