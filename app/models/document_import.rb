# Puts one document into the memory, with everything HTM makes of it: embedding,
# tags, propositions and entities. That takes the models about a minute.
class DocumentImport
  # HTM's jobs log an error and go on, so each is asked for its stamp afterwards
  STEPS = {
    embedding:    HTM::Jobs::GenerateEmbeddingJob,
    tags:         HTM::Jobs::GenerateTagsJob,
    propositions: HTM::Jobs::GeneratePropositionsJob,
    entities:     HTM::Jobs::GenerateEntitiesJob
  }.freeze

  # The models could not finish; another try may
  class Unfinished < StandardError; end

  # HTM's settings for a process that imports: every step at once, in order
  def self.prepare!
    HTM::Jobs::Runner.connect!
    config      = HTM.config
    proposition = config.proposition
    config.job.backend    = :inline
    config.entity.enabled = true
    proposition.enabled   = true
    proposition.tag_mode  = :inherit # the document's tags; :each is one more call per proposition
  end

  # Whether LM Studio is there with the model that reads the documents
  #
  # @raise [Htmseek::Crew::Model::Unreachable]
  def self.check_models!
    entity = HTM.config.entity
    Htmseek::Crew::Model.new(name: entity.model, provider: entity.provider.to_sym).check!(setting: "config/models.yml")
  end

  attr_reader :document, :collection

  def initialize(document)
    @document   = document
    @collection = document.collection
  end

  # Does what is not done yet, so it can be run again after an interruption
  #
  # @return [Array<Integer>] the document's memories
  # @raise [Unfinished, StandardError]
  def call
    version = document.versions_dataset.order(:number).last
    collection.within do
      nodes = Htmseek::Memory::Store.new(collection).store(document, version)
      finish_all(nodes)
      nodes
    end
  end

  # @param node_id [Integer]
  # @return [Array<Symbol>] the steps without a stamp. None for a memory that
  #   HTM has merged into a near duplicate meanwhile.
  def self.missing(node_id)
    node = HTM::Models::Node.first(id: node_id) or return []
    STEPS.keys.reject { HTM::EnrichmentStamp.on?(node, it) }
  end

  private
    # @raise [Unfinished]
    def finish_all(nodes)
      left = nodes.to_h { [ it, self.class.missing(it) ] }.reject { |_, steps| steps.empty? }
      return if left.empty?

      left.each { |node_id, steps| steps.each { finish(it, node_id) } }
      collection.changed!
      check_finished!(left.keys)
    end

    def check_finished!(nodes)
      left = nodes.flat_map { self.class.missing(it) }.uniq
      raise Unfinished, "Not finished: #{left.to_sentence}" if left.any?
    end

    def finish(step, node_id)
      more = step == :propositions ? { robot_id: Htmseek::Memory.with(&:robot_id) } : {}
      STEPS.fetch(step).perform(node_id:, **more)
    end
end
