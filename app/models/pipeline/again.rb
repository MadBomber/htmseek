# Has done again what failed. Not within a transaction, as it asks for jobs.
class Pipeline::Again
  ENRICHER = "enricher:"

  # @param collection [Collection]
  # @param rows [Array<Hash>] of Pipeline::Records
  def initialize(collection, rows)
    @collection = collection
    @by_step    = rows.group_by { it[:name] }
  end

  # @return [void]
  def call
    store
    ask_htm
    ask_enrichers
    LeftoverJobs.clear
    [ ImportNextDocumentJob, FindEnrichingJob ].each(&:perform_later)
  end

  private
    def store = Document.where(id: numbers("store")).failed_to_store.all.each(&:retry)

    def ask_htm
      @collection.within { Pipeline::Memories::STEPS.each { |step| Htmseek::Memory::Steps.again(numbers(step.to_s, :node_id), [ step ]) } }
    end

    def ask_enrichers
      @by_step.keys.grep(/\A#{ENRICHER}/o).each { |step| Enrichment.failed.where(document_id: numbers(step), enricher: step.delete_prefix(ENRICHER)).ask_again }
    end

    # @param step [String]
    # @return [Array<Integer>]
    def numbers(step, column = :document_id) = @by_step.fetch(step, []).map { it[column] }.uniq
end
