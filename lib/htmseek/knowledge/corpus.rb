# frozen_string_literal: true

module Htmseek
  module Knowledge
    # The entities of a dataset and the articles they are in. An entity is in an
    # article that names it itself or in one of its propositions, merges
    # followed; two that share an article are "mentioned together".
    class Corpus
      NONE = Set.new.freeze

      attr_reader :dataset

      # @param dataset [Htmseek::Dataset]
      def initialize(dataset)
        @dataset  = dataset
        @by_id    = dataset.entities.to_h { [ it.id, it ] }
        @articles = @by_id.transform_values { it.article_ids.to_set }
      end

      # @return [Array<Integer>] of all entities
      def ids = @by_id.keys

      # @return [Htmseek::Dataset::Entity, nil]
      def entity(id) = @by_id[id]

      # @return [Hash{Integer => Array<Integer>}] articles of each entity
      def article_ids = @by_id.transform_values(&:article_ids)

      # @return [Set<Integer>] the articles an entity is in; none for one that is not there
      def articles_of(id) = @articles.fetch(id, NONE)

      # @return [Set<Integer>] the articles two entities are both in
      def shared(one, other) = articles_of(one) & articles_of(other)

      # @return [Boolean] whether two entities share an article
      def meet?(one, other) = articles_of(one).intersect?(articles_of(other))

      # @param type [String, Symbol]
      # @return [Array<Integer>] entities of the type
      def of_type(type) = @by_id.values.select { it.type == type.to_s }.map(&:id)

      # @return [Set<Integer>] entities named in the same proposition (sentence) as +id+, itself too
      def sentence_mates(id) = (@sentence_mates ||= mates_of_all).fetch(id, NONE)

      private

      # @return [Hash{Integer => Set<Integer>}]
      def mates_of_all
        named = @dataset.propositions.map { survivors(it.entity_ids) }
        pairs = named.flat_map { it.product(it) }
        pairs.group_by(&:first).transform_values { it.to_set(&:last) }
      end

      # @return [Array<Integer>] the entities that +ids+ were merged into
      def survivors(ids) = ids.filter_map { @dataset.entity(it)&.id }.uniq
    end
  end
end
