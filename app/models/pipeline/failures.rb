# The documents of which a step failed for good: why, and trying them again
class Pipeline::Failures
  # step: its title, message: what went wrong, in one line
  Failure = Data.define(:document, :step, :message)

  # @param collection [Collection]
  # @param documents [Sequel::Dataset] of it that are looked at
  def initialize(collection, documents)
    @collection = collection
    @documents  = documents
  end

  # @return [Integer] how many documents
  def count = ids.size

  # @param limit [Integer] of documents
  # @return [Array<Failure>] each step that failed, the oldest document first
  def first(limit)
    chosen = ids.first(limit)
    known  = Document.where(id: chosen).as_hash(:id)
    [ *unstored(chosen), *of_htm(chosen), *of_enrichers(chosen) ].sort_by.with_index { |(id), at| [ id, at ] }
                                                                 .map { |id, step, message| Failure.new(document: known[id], step:, message:) }
  end

  # Has every step that failed done again. Not within a transaction, as it asks for jobs.
  #
  # @return [Integer] how many documents
  def retry
    documents = Document.where(id: ids)
    documents.failed_to_store.all.each(&:retry)
    @collection.within { Htmseek::Memory::Steps.again(memories(ids).select_map(:node_id)) }
    Enrichment.failed.where(document_id: ids).ask_again
    LeftoverJobs.clear
    [ ImportNextDocumentJob, FindEnrichingJob ].each(&:perform_later)
    count
  end

  private
    def ids = @ids ||= Pipeline.new(@collection).failed(@documents)

    # @return [Sequel::Dataset] document_id and node_id; to be read within the collection
    def memories(ids) = Pipeline::Memories.of(Document.where(id: ids))

    # @return [Array<Array(Integer, String, String)>] number of the document, step, message
    def unstored(ids) = Document.where(id: ids).failed_to_store.select_map(%i[id error]).map { |id, error| [ id, title("store"), error ] }

    def of_htm(ids)
      failed = memories(ids).join(:step_failures, node_id: :node_id).distinct.order(:document_id, :step)
      @collection.within { failed.select_map(%i[document_id step message]) }.map { |id, step, message| [ id, title(step), message ] }
    end

    def of_enrichers(ids)
      Enrichment.failed.where(document_id: ids).order(:enricher).select_map(%i[document_id enricher error]).map { |id, name, error| [ id, title("enricher:#{name}"), error ] }
    end

    # @param name [String] of a step; that of an enricher whose plugin is gone stays as it is
    def title(name) = (@titles ||= Pipeline::Levels.new(@collection).steps.to_h { [ it.name, it.title ] }).fetch(name, name.humanize)
end
