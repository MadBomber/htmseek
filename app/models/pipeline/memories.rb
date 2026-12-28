# The memories that belong to documents: the pieces of their current texts, and the
# propositions that were taken from those. The queries are run within the collection.
class Pipeline::Memories
  # What HTM does with each
  STEPS = Htmseek::Memory::Steps::ALL
  NODE  = Sequel[:nodes][:id]
  # What a memory must have before a step can be done
  READY = { relationships: Sequel.~(Sequel[:nodes][:embedding] => nil) }.freeze

  class << self
    # @param documents [Sequel::Dataset]
    # @param made [Sequel::Dataset] ids of the propositions that are looked at
    # @return [Sequel::Dataset] document_id and node_id
    def of(documents, made: HTM::Models::NodeLink.proposition_ids)
      pieces = pieces_of(documents)
      pieces.union(taken_from(pieces, made), from_self: false).from_self(alias: :part)
    end

    # @param documents [Sequel::Dataset]
    # @return [Sequel::Dataset] for each document with memories how far each of STEPS is with them, and
    #   pending: whether one waits with any of them
    def levels(documents)
      waits = Sequel.function(:bool_or, Sequel.expr(Pipeline::Step::WAITING => STEPS)).as(:pending)
      nodes = of(documents, made: unfinished).join(HTM::Models::Node.dataset.select(:id, :embedding, :metadata).as(:nodes), id: :node_id)
      nodes.select(:document_id, *each_step { level(it) }).from_self.group(:document_id)
           .select(:document_id, waits, *each_step { Sequel.function(:max, it) })
    end

    # Of whatever collection
    #
    # @param node_ids [Array<Integer>]
    # @return [Hash{Integer => Array<Integer>}] each memory => numbers of the documents it belongs to
    def owners(node_ids)
      return {} if node_ids.empty?

      pieces = pieces_of(Document.dataset)
      taken  = taken_from(pieces, node_ids)
      pieces.where(node_id: node_ids).union(taken, from_self: false).select_hash_groups(:node_id, :document_id)
    end

    # @param step [Symbol] of STEPS
    # @return [Sequel::SQL::BooleanExpression] whether the step can be done with a memory, and neither was nor failed
    def waits(step) = Sequel.&({ level(step) => Pipeline::Step::WAITING }, READY.fetch(step, true))

    # @param named [Object] SQL for the name of a step
    # @return [Sequel::SQL::BooleanExpression] whether that step failed with a memory
    def fails(named) = Sequel.|(*STEPS.map { |step| Sequel.&({ named => step.to_s }, { level(step) => Pipeline::Step::FAILED }) })

    private
      # @yieldparam step [Symbol]
      # @yieldreturn [Object] SQL for the column of the step
      def each_step = STEPS.map { |step| yield(step).as(step) }

      def pieces_of(documents)
        HTM.db[:htmseek_pieces].join(:htmseek_versions, id: :version_id, current: true)
                               .where(document_id: documents.unordered.select(Document::ID)).select(:document_id, :node_id)
      end

      def taken_from(pieces, made)
        link = Sequel[:node_links]
        from = link[:from_node_id]
        HTM.db[:node_links].join(pieces, { node_id: link[:to_node_id] }, table_alias: :piece)
                           .where(link[:kind] => "derived_from", link[:process] => "proposition_job", from => made).select(Sequel[:piece][:document_id], from)
      end

      # Of many propositions the few that matter here
      def unfinished = HTM::Models::Node.where(Sequel.expr(embedding: nil) | Sequel.~(related)).select(:id)

      def level(step)
        Pipeline::Step.level(done: Sequel.~(needs(step)), failed: failed(step), none: (never_related if step == :relationships))
      end

      # A proposition gets an embedding and relations only: the rest it has from its source
      def needs(step)
        return Sequel.~(related) if step == :relationships

        open = HTM::StepFailures.not_done(step)
        step == :embedding ? open : open & Sequel.~(proposition)
      end

      # Relations are looked for once there is an embedding, so never when that failed
      def never_related = Sequel.expr(Sequel[:nodes][:embedding] => nil) & failed(:embedding)

      # Asked for each memory by itself: a list of all would be gone through for each of them once it no longer
      # fits into PostgreSQL's working memory
      def related     = Htmseek::Memory::Relations.found.where(node_id: NODE).exists
      def proposition = HTM::Models::NodeLink.proposition_ids.where(from_node_id: NODE).exists
      def failed(step) = HTM.db[:step_failures].where(node_id: NODE, step: step.to_s).select(1).exists
  end
end
