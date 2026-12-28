# A job that works on one collection, the number of which is its first argument.
# Everything it does is within the collection; when that is gone, there is nothing to do.
class CollectionJob < ApplicationJob
  around_perform do |job, work|
    collection = Collection[job.arguments.first]
    job.collection = collection
    collection&.within(&work)
  end

  # Of the arguments, never given with them: a job is stored in another database
  attr_accessor :collection

  # Asks for it for every collection that has a source of that kind
  #
  # @param kind [String]
  # @return [void]
  def self.for_each(kind)
    Source.where(kind:).distinct.order(:collection_id).select_map(:collection_id).each { perform_later(it) }
  end
end
