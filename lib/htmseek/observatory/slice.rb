# frozen_string_literal: true

module Htmseek
  class Observatory
    # What the filters are set to; nil leaves one out.
    # from, to: years; topic: id; type: of an entity
    Filter = Data.define(:from, :to, :topic, :type) do
      # @param article [Dataset::Article]
      # @return [Boolean] whether it is of the topic and of the years
      def fits?(article) = [ nil, article.topic ].include?(topic) && in_years?(article.year)

      # @param entity_type [String]
      # @return [Boolean]
      def of_type?(entity_type) = [ nil, entity_type ].include?(type)

      private

      def in_years?(year)
        return true unless from || to

        year ? Range.new(from, to).cover?(year) : false
      end
    end

    # An entity and the articles of a slice that name it
    Naming = Data.define(:entity, :articles) do
      def id = entity.id
      def type = entity.type
      def name = entity.name
      def size = articles.size
      def article_ids = articles.map(&:id)

      # By it the entity in most articles is found; of several, the one with the lowest id
      def rank = [ size, -id ]

      # @return [Hash] as a term that Change compares
      def term = { id:, name:, articles: article_ids }

      # @return [Hash]
      def row = { id:, name:, type:, articles: article_ids }
    end

    # The articles that all charts are about: those of some years, of one topic,
    # and that name an entity of one type. And what these articles name.
    class Slice
      EVERYWHERE = 1 / 3r # an entity in more of the articles than this joins everything to everything

      attr_reader :dataset

      # @param dataset [Dataset]
      # @param filter [Filter]
      def initialize(dataset, filter)
        @dataset = dataset
        @filter  = filter
      end

      # @return [Array<Dataset::Article>]
      def articles = @articles ||= @dataset.articles.select { @filter.fits?(it) && names_type?(it) }

      # @return [Array<Dataset::Topic>] with only the articles that are here, and without those that have none
      def topics
        grouped = articles.group_by(&:topic).transform_values { |own| own.map(&:id) }
        @dataset.topics.filter_map do |topic|
          own = grouped[topic.id]
          topic.with(article_ids: own) if own
        end
      end

      # @return [Array<Naming>] each entity named here, with its articles
      def namings
        @namings ||= gather(&:entity_ids).transform_keys { @dataset.entity(it) }
                                         .filter_map { |entity, articles| Naming.new(entity:, articles:) if entity && @filter.of_type?(entity.type) }
      end

      # @return [Boolean] whether an entity in so many articles is named nearly everywhere
      def everywhere?(count) = count > EVERYWHERE * articles.size

      # @return [Hash{Dataset::Tag => Array<Integer>}] articles of each heading, see Headings
      def headings = gather { headings_of(it) }.transform_values { |own| own.map(&:id) }

      # A heading that is in several branches is one term here
      #
      # @return [Array<Hash>] id:, name:, articles:
      def heading_terms
        headings.group_by { |tag, _own| tag.label }.map do |name, same|
          tags, articles = same.transpose
          { id: tags.first.id, name:, articles: articles.flatten.uniq }
        end
      end

      # @return [Array<Dataset::Tag>] the headings of an article
      def headings_of(article) = article.tag_ids.filter_map { @dataset.tag(it) }.select(&:vocabulary)

      private

      def names_type?(article)
        @filter.type.nil? || article.entity_ids.any? { @filter.of_type?(@dataset.entity(it)&.type) }
      end

      # @yieldparam article [Dataset::Article]
      # @yieldreturn [Array] what it has
      # @return [Hash{Object => Array<Dataset::Article>}] the articles that have each
      def gather
        pairs = articles.flat_map { |article| yield(article).product([ article ]) }
        pairs.group_by(&:first).transform_values { it.map(&:last) }
      end
    end
  end
end
