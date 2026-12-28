# How far documents are as Pipeline worked it out at first: a query for each answer, with lists of all
# propositions and of all relations that were found. The numbers of today's one query must be the same.
module FirstPipeline
  STEPS = Pipeline::Memories::STEPS
  NODE  = Pipeline::Memories::NODE

  module_function

  # @param collection [Collection]
  # @return [Hash] of the answers of Pipeline::Report
  def answers(collection)
    Pipeline::Memories.stub(:levels, ->(documents) { levels(documents) }) do
      every = Pipeline::Levels.new(collection).every_document
      { whole: count(collection, every).first, by_source: count(collection, every.join(:htmseek_listings, document_id: :document_id).group(:source_id), :source_id).to_h { [ it[:source_id], it ] } }
    end
  end

  def count(collection, documents, *more)
    columns = Pipeline::Levels.new(collection).columns
    numbers = [ *columns, :level ].product(Pipeline::Step::NAMES.keys).map { |column, level| Sequel.function(:count).*.filter(column => level).as(:"#{column}_#{level}") }
    collection.within { documents.select(*more, *numbers).all }
  end

  def levels(documents)
    waits = Sequel.function(:bool_or, Sequel.expr(Pipeline::Step::WAITING => STEPS)).as(:pending)
    nodes = Pipeline::Memories.of(documents, made: unfinished).join(HTM::Models::Node.dataset.select(:id, :embedding, :metadata).as(:nodes), id: :node_id)
    nodes.select(:document_id, *STEPS.map { level(it).as(it) }).from_self.group(:document_id).select(:document_id, waits, *STEPS.map { Sequel.function(:max, it).as(it) })
  end

  def unfinished = HTM::Models::Node.where(Sequel.expr(embedding: nil) | Sequel.~(id: Htmseek::Memory::Relations.found)).select(:id)

  def level(step)
    return related if step == :relationships

    Pipeline::Step.level(done: Sequel.~(needs(step)), failed: failed(step))
  end

  def needs(step)
    open = HTM::StepFailures.not_done(step)
    step == :embedding ? open : open & Sequel.~(NODE => HTM::Models::NodeLink.proposition_ids)
  end

  def related
    never = Sequel.expr(Sequel[:nodes][:embedding] => nil) & failed(:embedding)
    Pipeline::Step.level(done: Sequel.expr(NODE => Htmseek::Memory::Relations.found), failed: failed(:relationships), none: never)
  end

  def failed(step) = HTM.db[:step_failures].where(node_id: NODE, step: step.to_s).select(1).exists
end
