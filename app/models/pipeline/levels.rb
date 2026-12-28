# For each document of a collection a row that says how far each step is with it
# (Pipeline::Step). The queries are run within the collection.
class Pipeline::Levels
  Step = Pipeline::Step

  # The columns of what HTM does
  OF_HTM = Pipeline::Memories::STEPS
  TITLES = { store: "Stored", embedding: "Embedding", tags: "Tags", propositions: "Propositions", entities: "Entities", relationships: "Relationships" }.freeze

  # @param collection [Collection]
  def initialize(collection) = @collection = collection

  # @return [Array<Step>] in their order
  def steps = @steps ||= [ store, *OF_HTM.map { of_htm(it) }, *enrichers ]

  # @return [Array<Symbol>]
  def columns = steps.map(&:column)

  # @return [Sequel::Dataset] document_id, a column for each step (NULL: it is not for this document, or not
  #   yet), level, how far the document is as a whole, and pending, whether HTM has still something to do, also when a step failed
  def every_document = of(@collection.documents_dataset)

  # @param documents [Sequel::Dataset]
  # @return [Sequel::Dataset] the same, without those that are forgotten
  def of(documents)
    id   = Document::ID
    rows = HTM.db.from(documents.live.unordered.select_all(:htmseek_documents).as(:htmseek_documents))
                 .left_join(Pipeline::Memories.levels(documents).as(:memories), document_id: id)
    works.each_with_index { |work, at| rows = rows.left_join(:htmseek_enrichments, { document_id: id, enricher: work.about.name }, table_alias: :"gift_#{at}") }
    rows.select(id.as(:document_id), *each_level).from_self.select_all.select_append(whole.as(:level)).from_self
  end

  private
    def each_level = [ *steps.map { it.level.as(it.column) }, Sequel.function(:coalesce, Sequel[:memories][:pending], false).as(:pending) ]

    def works = @works ||= Htmseek::Enriching.all(@collection)

    def enrichers = @enrichers ||= works.each_with_index.map { |work, at| of_enricher(work.about, at) }

    # As far as the step that is worst off; an enricher that has not answered yet is passed over
    def whole = Sequel.function(:greatest, :store, *OF_HTM, *enrichers.map(&:failure))

    def store
      failed_at, started_at = %i[failed_at started_at].map { Sequel[:htmseek_documents][it] }
      failed = Sequel.~(failed_at => nil) & { started_at => nil }
      Step.new(name: "store", column: :store, title: TITLES[:store], level: Step.level(done: Sequel.~(Document::ID => Version.ahead.select(:document_id)), failed:))
    end

    def of_htm(step)
      level = Sequel.case({ stored => Sequel.function(:coalesce, Sequel[:memories][step], Step::DONE) }, nil)
      Step.new(name: step.to_s, column: step, title: TITLES[step], level:)
    end

    # @param about [Htmseek::EnricherInfo]
    # @param at [Integer] its place among them
    def of_enricher(about, at)
      name, title, kinds = about.to_h.values_at(:name, :title, :kinds)
      state = Sequel[:"gift_#{at}"][:state]
      mine  = kinds ? stored & { Sequel[:htmseek_documents][:kind] => kinds } : stored
      level = Step.level(done: Sequel.expr(state => "done"), failed: Sequel.expr(state => "failed"), none: Sequel.~(mine))
      Step.new(name: "enricher:#{name}", column: :"enricher_#{at}", title:, level:)
    end

    def stored = Sequel.expr(Document::ID => Version.where(current: true).select(:document_id))
end
