# Puts one article into the memory, with everything HTM makes of it: embedding,
# tags, propositions and entities. That takes the models about a minute.
class PubmedImport
  ROBOT = "PubMed Reader"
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
    proposition.tag_mode  = :inherit # the article's tags; :each is one more call per proposition
  end

  # Whether LM Studio is there with the model that reads the articles
  #
  # @raise [Htmseek::Crew::Model::Unreachable]
  def self.check_models!
    entity = HTM.config.entity
    Htmseek::Crew::Model.new(name: entity.model, provider: entity.provider.to_sym).check!(setting: "config/models.yml")
  end

  attr_reader :article

  def initialize(article) = @article = article

  # Does what is not done yet, so it can be run again after an interruption
  #
  # @return [Integer] the memory's id
  # @raise [Unfinished, StandardError]
  def call
    id = stored || remember
    article.update!(node_id: id)
    missing(id).each { |step| finish(step, id) }
    check_finished!(id)
    id
  end

  # @return [Array<Symbol>] the steps without a stamp. None for a memory that
  #   HTM has merged into a near duplicate meanwhile.
  def missing(id)
    node = HTM::Models::Node.first(id:) or return []
    STEPS.keys.reject { HTM::EnrichmentStamp.on?(node, it) }
  end

  private
    # @return [Integer, nil] the article's memory, if there is one already
    def stored
      HTM.db[:nodes].where(deleted_at: nil, namespace: HTM::Namespace.home)
         .where(Sequel.lit("metadata @> ?::jsonb", { source: "pubmed", pmid: article.pmid }.to_json)).get(:id)
    end

    # Its id is noted at once, before the slow part
    def remember
      reader.remember(article.content, occurred_at: article.published_on&.iso8601, metadata: article.metadata) { article.update!(node_id: it) }
    end

    # @raise [Unfinished]
    def check_finished!(id)
      left = missing(id)
      raise Unfinished, "Not finished: #{left.to_sentence}" if left.any?
    end

    def finish(step, node_id)
      more = step == :propositions ? { robot_id: reader.robot_id } : {}
      STEPS.fetch(step).perform(node_id:, **more)
    end

    def reader = @reader ||= HTM.new(robot_name: ROBOT)
end
