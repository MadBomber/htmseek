# frozen_string_literal: true

module Htmseek
  module Memory
    # What the models have still to do with the pieces of a collection: those of its documents that are
    # stored and not at their end, so that what is done long ago is not looked at
    class Backlog
      # @param collection [::Collection]
      def initialize(collection) = @collection = collection

      # @param upto [Integer] where the counting stops
      # @return [Integer] slow steps that wait
      def slow_steps(upto:)
        @collection.within do
          Steps::SLOW_STEPS.map { pieces.where(::Pipeline::Memories.waits(it)).select(1) }.reduce { |all, one| all.union(one, all: true) }.limit(upto).count
        end
      end

      # @return [Integer] pieces on which a slow step waits
      def pieces_waiting
        @collection.within { pieces.where(Sequel.|(*Steps::SLOW_STEPS.map { ::Pipeline::Memories.waits(it) })).count }
      end

      private

      # @return [Sequel::Dataset] of HTM::Models::Node
      def pieces
        under_way = ::Document.where(collection_id: @collection.id, imported_at: nil).live.stored
        held      = ::Piece.join(:htmseek_versions, id: :version_id, current: true).where(document_id: under_way.select(:id))
        HTM::Models::Node.where(HTM::Models::Node::ID => held.select(:node_id))
      end
    end
  end
end
