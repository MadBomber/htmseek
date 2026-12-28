# frozen_string_literal: true

module Htmseek
  class Observatory
    # The charts that are lists: the values of a facet, how much each article says,
    # and how often the entities of each type are named
    module Tables
      ROWS  = 12
      BANDS = { "1 article" => 1..1, "2 articles" => 2..2, "3 or more" => 3.. }.freeze

      module_function

      # How many articles have each value of a facet; one with several values counts for each
      #
      # @param articles [Array<Dataset::Article>]
      # @param key [String] of the facet
      # @return [Hash] rows: the values that most articles have, { value:, articles: }, the value nil for
      #   those that have none; count: all of them; once: with one article
      def values(articles, key, limit: ROWS)
        pairs    = articles.flat_map { |article| [ article.facets[key] ].flatten.product([ article.id ]) }
        by_value = pairs.group_by(&:first).transform_values { |own| own.map(&:last) }
        rows     = by_value.map { |value, ids| { value:, articles: ids } }.sort_by { [ -it[:articles].size, it[:value].to_s.downcase ] }
        { rows: rows.first(limit), count: rows.size, once: by_value.values.count(&:one?) }
      end

      # Is what was drawn from an article a matter of how much it says?
      #
      # @return [Hash] rows: one for each article; correlation: Spearman's
      def facts(articles)
        rows = articles.map { { article: it.id, title: it.title, words: it.abstract.split.size, facts: it.proposition_ids.size } }
        words, facts = %i[words facts].map { |column| rows.map { it[column] } }
        { rows:, correlation: Change.rank_correlation(words, facts)&.round(2) }
      end

      # @param namings [Array<Naming>]
      # @return [Array<Hash>] entities of each type by how many articles name them
      def names(namings) = namings.group_by(&:type).flat_map { |type, own| bands(type, own) }

      # @param namings [Array<Naming>] of one type
      # @return [Array<Hash>] one for each band that has an entity
      def bands(type, namings)
        rows = BANDS.values.each_with_index.map do |range, order|
          found = namings.select { range.cover?(it.size) }
          { type:, band: BANDS.keys[order], order:, count: found.size, of: namings.size, articles: found.flat_map(&:article_ids).uniq }
        end
        rows.reject { it[:count].zero? }
      end
    end
  end
end
