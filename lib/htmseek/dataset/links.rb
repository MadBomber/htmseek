# frozen_string_literal: true

module Htmseek
  class Dataset
    # Which memory belongs to which articles, and what each names and is tagged
    # with. What a proposition has, its article has too.
    #
    # A memory belongs to several articles when they have the same text, or a
    # piece in common, and a proposition also when it was taken from each of them. What was read from it is then from all of them.
    class Links
      # @return [Hash{Integer => Array<Integer>}] articles of each piece and proposition
      attr_reader :owners

      # @param pairs [Array<Array>] key and value
      # @return [Hash{Object => Array}] distinct values of each key
      def self.grouped(pairs) = pairs.group_by(&:first).transform_values { |list| list.map(&:last).uniq }

      # @param rows [Hash{Symbol => Array<Hash>}] see Graph.rows
      # @param merged [Hash] see Graph.merges
      def initialize(rows, merged)
        @owners   = read_owners(rows)
        @mentions = rows[:mentions].map { [ it[:node_id], Graph.survivor(it[:entity_id], merged) ] }.uniq
        @taggings = rows[:taggings].map { it.values_at(:node_id, :tag_id) }
      end

      # @return [Hash{Integer => Array<Integer>}] entities of each memory
      def entities_of_memories = self.class.grouped(@mentions)

      # @return [Hash{Integer => Array<Integer>}] entities of each article
      def entities_of_articles = self.class.grouped(owned(@mentions))

      # @param propositions [Array<Integer>]
      # @return [Hash{Integer => Array<Integer>}] those of each article
      def facts_of_articles(propositions) = self.class.grouped(propositions.flat_map { owners_of(it).product([ it ]) })

      # @return [Hash{Integer => Array<Integer>}] tags of each article
      def tags_of_articles = self.class.grouped(owned(@taggings))

      # @return [Hash{Integer => Array<Integer>}] memories that name each entity
      def memories_of_entities = self.class.grouped(@mentions.map(&:reverse))

      # @return [Hash{Integer => Array<Integer>}] memories that have each tag
      def memories_of_tags = self.class.grouped(@taggings.map(&:reverse))

      # @param nodes [Array<Integer>] memories
      # @return [Array<Integer>] their articles
      def articles_of(nodes) = nodes.flat_map { @owners.fetch(it, []) }.uniq

      # @param node_id [Integer] a proposition's
      # @return [Array<Integer>] the articles that have it
      def owners_of(node_id) = @owners.fetch(node_id, [])

      private

      # @return [Array<Array>] the pairs with the article in place of the memory
      def owned(pairs) = pairs.flat_map { |node, value| owners_of(node).product([ value ]) }

      # A proposition belongs to the articles of every piece it was taken from
      def read_owners(rows)
        grouped = self.class.method(:grouped)
        pieces  = grouped.call(rows[:pieces].map { it.values_at(:node_id, :document_id) })
        facts   = rows[:links].flat_map { |link| pieces.fetch(link[:to_node_id], []).map { [ link[:from_node_id], it ] } }
        grouped.call(facts).merge(pieces)
      end
    end
  end
end
