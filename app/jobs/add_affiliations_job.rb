# Asks PubMed where the authors of new articles work, so that Search can find
# them by it. When PubMed does not answer, the next run asks again.
class AddAffiliationsJob < ApplicationJob
  queue_as :feeds

  def perform
    HTM::Jobs::Runner.connect!
    rows = PubmedAffiliations.missing({ "source" => "pubmed" })
    ImportQueue.changed! if rows.any? && PubmedAffiliations.add(rows).positive?
  rescue *PubmedMesh::ERRORS => e
    logger.error "PubMed could not be asked for affiliations: #{e.class}: #{e.message.lines.first&.strip}"
  end
end
