# Puts documents that wait into the memory, of whatever collection, the oldest first. No model is
# asked for that, so it takes moments; their steps are HTM's jobs then, in the queue htm. The queue
# import has one thread (config/queue.yml). A source that is paused stops after the document at work.
class ImportNextDocumentJob < ApplicationJob
  queue_as :import

  AT_ONCE = 20 # documents one job takes, so that others have their turn and a pause is noticed

  def perform
    return if ImportQueue.current.held?

    taken = AT_ONCE.times.take_while { import_next }.size
    return if taken.zero?

    documents_wait? ? self.class.perform_later : FindEnrichingJob.perform_later
  end

  private
    def documents_wait? = !Document.importable.empty?

    # @return [Boolean] whether there may be more to do
    def import_next
      document = Document.claim or return false
      import(document)
      !ImportQueue.current.held?
    end

    def import(document)
      document.import
      ImportQueue.clear
    rescue StandardError => e
      settle(document, ImportProblem.new(e))
    end

    # @param problem [ImportProblem]
    def settle(document, problem)
      logger.error "Import of #{document.kind} #{document.key}: #{problem.summary}"
      document.not_imported(problem, tries: Htmseek::Settings.get("core", "import_tries")) if document.exists? # its source may have been removed meanwhile
      problem.hold_queue
    end
end
