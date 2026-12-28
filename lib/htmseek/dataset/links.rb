# frozen_string_literal: true

module Atlas
  class Dataset
    # Which memory belongs to which article, and what each names and is tagged
    # with. What a proposition has, its article has too.
    class Links
      # @return [Hash{Integer => Integer}] article of each article and proposition
      attr_reader :owners

      # @param row [Hash] a memory
      def self.article?(row) = row[:metadata].to_h["source"] == "pubmed"

      # @param pairs [Array<Array>] key and value
      # @return [Hash{Object => Array}] distinct values of each key
      def self.grouped(pairs) = pairs.group_by(&:first).transform_values { |list| list.map(&:last).uniq }

      # @param rows [Hash{Symbol => Array<Hash>}] see PubmedGraph.rows
      # @param merged [Hash] see PubmedGraph.merges
      def initialize(rows, merged)
        @owners   = owners_of(rows)
        @mentions = rows[:mentions].map { [ it[:node_id], PubmedGraph.survivor(it[:entity_id], merged) ] }.uniq
        @taggings = rows[:taggings].map { it.values_at(:node_id, :tag_id) }
      end

      # @return [Hash{Integer => Array<Integer>}] entities of each memory
      def entities_of_memories = self.class.grouped(@mentions)

      # @return [Hash{Integer => Array<Integer>}] entities of each article
      def entities_of_articles = self.class.grouped(owned(@mentions))

      # @return [Hash{Integer => Array<Integer>}] tags of each article
      def tags_of_articles = self.class.grouped(owned(@taggings))

      # @return [Hash{Integer => Array<Integer>}] memories that name each entity
      def memories_of_entities = self.class.grouped(@mentions.map(&:reverse))

      # @return [Hash{Integer => Array<Integer>}] memories that have each tag
      def memories_of_tags = self.class.grouped(@taggings.map(&:reverse))

      # @param nodes [Array<Integer>] memories
      # @return [Array<Integer>] their articles
      def articles_of(nodes) = nodes.filter_map { @owners[it] }.uniq

      private

      # @return [Array<Array>] the pairs with the article in place of the memory
      def owned(pairs)
        pairs.filter_map do |node, value|
          article = @owners[node]
          [ article, value ] if article
        end
      end

      def owners_of(rows)
        own = rows[:memories].select { Links.article?(it) }.map { it[:id] }.to_h { [ it, it ] }
        rows[:links].map { it.values_at(:from_node_id, :to_node_id) }.each do |from, to|
          own[from] ||= to if own[to] == to
        end
        own
      end
    end
  end
end
