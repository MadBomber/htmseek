# The records of what failed for good, of whatever kind, as rows alike: document_id, node_id (NULL: it is about
# the document as a whole), name (of the step), error (a class), message and at. They are of the steps that
# Pipeline::Levels takes for failed, so what is counted here agrees with it.
class Pipeline::Records
  CLASS_FIRST = "^[A-Z][A-Za-z0-9_:]*(?=: )" # "Timeout::Error: no answer"

  # @param collection [Collection]
  # @param documents [Sequel::Dataset]
  # @param only [Hash] name: and error: that are looked at
  def initialize(collection, documents, only = {})
    @collection = collection
    @documents  = documents.live
    @only       = only
  end

  # @return [Array<Hash>]
  def all = read { every.order(:document_id, :name, :node_id).all }

  # @return [Array<Integer>]
  def document_ids = read { every.distinct.order(:document_id).select_map(:document_id) }

  # A memory that several documents share is there once
  #
  # @param limit [Integer]
  # @return [Array<Hash>] the last one first
  def latest(limit) = read { each_once.reverse(:at).order_append(:document_id, :name, :node_id).limit(limit).all }

  # @return [Array<Hash>] error:, count:, steps: and message: of the last one; what happened most, first
  def by_error
    last = Sequel.lit("(array_agg(message ORDER BY at DESC))[1]").as(:message)
    rows = each_once.group(:error).select(:error, Sequel.function(:count).*.as(:count), Sequel.function(:array_agg, :name).distinct.as(:steps), last)
    read { rows.order(Sequel.desc(:count), :error).all }
  end

  private
    def read(&) = @collection.within(&)

    def every
      rows = [ of_htm, of_enrichers ].reduce(unstored) { |all, more| all.union(more, all: true, from_self: false) }.from_self
      @only.empty? ? rows : rows.where(@only)
    end

    def each_once
      whose = Sequel.function(:coalesce, :node_id, Sequel[:document_id] * -1)
      every.distinct(:name, whose).order(:name, whose, :document_id).from_self
    end

    def unstored = said(@documents.failed_to_store, "store", :failed_at)

    def of_enrichers
      table = Sequel[:htmseek_enrichments]
      names = Htmseek::Enriching.all(@collection).map { it.about.name }
      asked = Enrichment.failed.where(document_id: @documents.stored.unordered.select(Document::ID), enricher: names)
      said(asked, Sequel.join([ "enricher:", table[:enricher] ]), :updated_at, document: table[:document_id])
    end

    # @param rows [Sequel::Dataset] with their error in one column, as ErrorReport writes it
    def said(rows, step, at, document: Document::ID)
      text = Sequel.cast(:error, :text)
      kind = Sequel.function(:substring, text, CLASS_FIRST)
      rest = Sequel.function(:regexp_replace, text, "#{CLASS_FIRST}: ", "")
      rows.unordered.naked.select(document.as(:document_id), Sequel.cast(nil, :bigint).as(:node_id), Sequel.cast(step, :text).as(:name),
                                  Sequel.function(:coalesce, kind, "Error").as(:error), rest.as(:message), Sequel[at].as(:at))
    end

    def of_htm
      node_id, step, error, message, at = %i[node_id step error_class message failed_at].map { Sequel[:step_failures][it] }
      rows = Pipeline::Memories.of(@documents).join(:step_failures, node_id: :node_id).join(HTM::Models::Node.dataset.as(:nodes), id: node_id)
      rows.where(Pipeline::Memories.fails(step)).select(Sequel[:part][:document_id], node_id, step.as(:name), error.as(:error), message, at.as(:at))
    end
end
