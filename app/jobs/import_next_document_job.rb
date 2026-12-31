# Puts documents that wait into the memory, the collections in turn and of each the oldest first. No model is
# asked for that, so it takes moments; their steps are HTM's jobs then, in the queue htm. The queue
# import has one thread (config/queue.yml). A source that is paused stops after the document at work.
class ImportNextDocumentJob < ApplicationJob
  queue_as :import

  AT_ONCE = 20 # documents one job takes, so that others have their turn and a pause is noticed

  def perform
    return if ImportQueue.current.held? || Htmseek::Memory::Breakers.trouble

    taken = places.times.take_while { import_next }.size
    return if taken.zero?

    documents_wait? && places > 1 ? self.class.perform_later : FindEnrichingJob.perform_later
  end

  # @return [Hash] for the row of its run; no collection when it had documents of several
  def notes
    return {} if documents.empty?

    here = documents.map(&:collection_id).uniq
    { step: "store", about: { documents: documents.map(&:id) }, collection_id: (here.first if here.one?) }
  end

  private
    # @return [Array<Document>] that it worked on
    def documents = @documents ||= []

    # While it is being tried whether a model answers again, one document a minute is enough (TickJob)
    def places         = Htmseek::Memory::Breakers.quiet? ? AT_ONCE : 1
    def documents_wait? = !Document.importable.empty?

    # @return [Boolean] whether there may be more to do
    def import_next
      document = Document.claim or return false
      documents << document
      import(document)
      !ImportQueue.current.held?
    end

    def import(document)
      document.import
      ImportQueue.look
    rescue StandardError => e
      self.trouble ||= e
      settle(document, ImportProblem.new(e))
    end

    # @param problem [ImportProblem]
    def settle(document, problem)
      logger.error "Import of #{document.kind} #{document.key}: #{problem.summary}"
      document.not_imported(problem, tries: Htmseek::Settings.get("core", "import_tries")) if document.exists? # its source may have been removed meanwhile
      problem.hold_queue
    end
end
