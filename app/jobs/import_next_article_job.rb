# Imports the next document that waits, of whatever collection, then asks for the
# one after it. The queue has one thread (config/queue.yml), so the models work on
# one document at a time, and a source that is paused stops after the one at work.
class ImportNextArticleJob < ApplicationJob
  queue_as :import

  TRIES = 3 # of a document that fails for a reason that may pass

  def perform
    return if ImportQueue.current.held?

    DocumentImport.check_models! if documents_wait?
    document = Document.claim or return
    ImportQueue.clear # the models answer
    import(document)
    documents_wait? ? self.class.perform_later : ask_pubmed_for_more
  rescue Htmseek::Crew::Model::Unreachable => e
    ImportQueue.hold(e.message)
  end

  private
    def documents_wait? = !Document.importable.empty?

    # What the feed does not have
    def ask_pubmed_for_more = [ AddAffiliationsJob, TagWithMeshJob ].each { it.for_each("pubmed") }

    def import(document)
      document.import
    rescue StandardError => e
      settle(document, ImportProblem.new(e))
    end

    # @param problem [ImportProblem]
    def settle(document, problem)
      logger.error "Import of #{document.kind} #{document.key}: #{problem.summary}"
      document.not_imported(problem, tries: TRIES) if document.exists? # its source may have been removed meanwhile
      problem.hold_queue
    end
end
