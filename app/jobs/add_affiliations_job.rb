# Asks PubMed where the authors of new articles work, so that Search can find
# them by it. When PubMed does not answer, the next run asks again.
class AddAffiliationsJob < CollectionJob
  queue_as :feeds

  # @param _collection_id [Integer]
  def perform(_collection_id)
    HTM::Jobs::Runner.connect!
    rows = PubmedAffiliations.missing(Htmseek::Origin::PUBMED)
    collection.changed! if rows.any? && PubmedAffiliations.add(rows).positive?
  rescue *PubmedMesh::ERRORS => e
    logger.error "PubMed could not be asked for affiliations: #{e.class}: #{ErrorReport.new(e).first_line}"
  end
end
