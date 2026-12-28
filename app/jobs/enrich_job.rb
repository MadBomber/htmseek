# Asks one enricher about a batch of documents. What goes wrong is written down
# with the documents, which are asked about again later.
class EnrichJob < CollectionJob
  queue_as :feeds

  # @param _collection_id [Integer]
  # @param enricher [String] its name
  # @param document_ids [Array<Integer>]
  def perform(_collection_id, enricher, document_ids)
    work  = Htmseek::Enriching.find(collection, enricher) or return # its plugin or the source is gone
    error = Htmseek::Enriching::Batch.new(work, document_ids).call or return
    logger.error "The enricher #{enricher}: #{ErrorReport.new(error).summary}"
  end
end
