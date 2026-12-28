# frozen_string_literal: true

module Htmseek
  class Search
    # What the filters offer
    module Choices
      module_function

      # @param labels [#call] gets paths, gives { path => { label: } } for those a vocabulary has a name for
      # @return [Hash]
      def choices(data, config: HTM.config, labels: Reader::Facts.method(:terms))
        entities = data.entities
        {
          entity_types: commonest(entities.map(&:type)), branches: named(branches(data), labels),
          entities: entities.sort_by { [ -it.article_ids.size, it.name ] }.map(&:name),
          rerank: reranking(config), embedding: config.embedding.model, tag_model: config.tag.model
        }
      end

      # @return [Array<Array(String, Integer)>] each value and how often it is there
      def commonest(values) = values.tally.sort_by { |value, count| [ -count, value ] }

      def reranking(config) = { on: config.rerank_enabled == true, scorer: !config.reranker.nil?, bound: config.rerank.max_adjustment }

      # @return [Array<Hash>] the branches, called what their vocabulary calls them
      def named(branches, labels)
        paths = branches.map { it[:path] }
        terms = labels.call(paths)
        branches.zip(paths).map { |branch, path| { **branch, label: terms.dig(path, :label) || branch[:label] } }
      end

      # The first two levels of the vocabularies' trees, those that several articles are in
      #
      # @return [Array<Hash>] path:, label:, level:, articles:, in the order of the tree
      def branches(data, least: 3)
        in_use = upper_levels(data.tags.select(&:vocabulary)).transform_values(&:size).select { |_, articles| articles >= least }
        in_use.sort_by { |path, _| path.split(":") }
              .map { |path, articles| { path:, label: TagPath.label(path).capitalize, level: TagPath.depth(path), articles: } }
      end

      # @return [Hash{String => Array<Integer>}] articles in each of the first two levels
      def upper_levels(tags)
        tags.each_with_object(Hash.new([])) do |tag, found|
          TagPath.levels(tag.name).first(2).each { found[it] |= tag.article_ids }
        end
      end
    end
  end
end
