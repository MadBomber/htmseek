# A job that works on one collection, the number of which is its first argument.
# Everything it does is within the collection; when that is gone, there is nothing to do.
class CollectionJob < ApplicationJob
  around_perform :within_collection

  # @return [Collection, nil]
  def collection = @collection ||= Collection[arguments.first]

  private
    def within_collection(&) = collection&.within(&)
end
