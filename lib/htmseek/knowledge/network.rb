# frozen_string_literal: true

module Htmseek
  module Knowledge
    # What the entities look like as a network. Only typed relations and strong
    # "mentioned together" edges count as ties.
    class Network
      # @return [Hash{Integer => Array<Integer>}] neighbours of each entity
      attr_reader :adjacency

      # @param ids [Array<Integer>] all entities
      # @param relations [Array<Hash>] see Relations.of
      # @param edges [Array<Cooccurrence::Edge>] the strong ones
      def initialize(ids, relations, edges)
        @adjacency   = Analysis.adjacency(ids, relations.map { Relations.ends(it) } + edges.map(&:ends))
        @communities = Analysis.communities(@adjacency)
        @betweenness = Analysis.betweenness(@adjacency)
      end

      # @return [Hash] how an entity is placed in the network
      def place(id) = { degree: @adjacency[id].size, community: @communities[id], betweenness: @betweenness[id].round(2) }
    end

    # Entities as the view draws them
    class Nodes
      # @param corpus [Corpus]
      # @param network [Network]
      def initialize(corpus, network)
        @corpus  = corpus
        @network = network
      end

      # @return [Hash]
      def row(id)
        entity = @corpus.entity(id)
        return { id:, name: "entity #{id}", type: "other", articles: 0 } unless entity

        name, type, article_ids = entity.to_h.values_at(:name, :type, :article_ids)
        { id:, name:, type:, articles: article_ids.size, article_ids:, **@network.place(id) }
      end

      # @return [Array<Hash>]
      def rows(ids) = ids.map { row(it) }
    end
  end
end
