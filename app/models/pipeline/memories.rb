# The memories that belong to documents: the pieces of their current texts, and the
# propositions that were taken from those. The queries are run within the collection.
class Pipeline::Memories
  # What HTM does with each
  STEPS = Htmseek::Memory::Steps::ALL

  class << self
    # @param documents [Sequel::Dataset]
    # @param made [Sequel::Dataset] ids of the propositions that are looked at
    # @return [Sequel::Dataset] document_id and node_id
    def of(documents, made: HTM::Models::NodeLink.proposition_ids)
      pieces = pieces_of(documents)
      pieces.union(taken_from(pieces, made), from_self: false).from_self(alias: :part)
    end

    # @param documents [Sequel::Dataset]
    # @return [Sequel::Dataset] for each document with memories how far each of STEPS is with them
    def levels(documents)
      bare = HTM::Models::Node.where(embedding: nil).select(:id) # of many propositions, the few that matter here
      of(documents, made: bare).join(HTM::Models::Node.dataset.select(:id, :embedding, :metadata).as(:nodes), id: :node_id)
                               .group(:document_id).select(:document_id, *STEPS.map { Sequel.function(:max, level(it)).as(it) })
    end

    private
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

      # A proposition gets an embedding only: the rest it has from its source
      def level(step)
        id     = Sequel[:nodes][:id]
        needs  = HTM::StepFailures.not_done(step)
        needs &= Sequel.~(id => HTM::Models::NodeLink.proposition_ids) unless step == :embedding
        Pipeline::Step.level(done: Sequel.~(needs), failed: HTM.db[:step_failures].where(node_id: id, step: step.to_s).select(1).exists)
      end
  end
end
