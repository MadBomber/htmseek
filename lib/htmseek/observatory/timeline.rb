# frozen_string_literal: true

module Htmseek
  class Observatory
    # How many articles each year and each topic has
    module Timeline
      module_function

      # Topics with the oldest articles on average come first
      #
      # @param articles [Array<Dataset::Article>]
      # @return [Hash] years: each year from first to last; topics: ids in order;
      #   cells: one for each topic and year that has an article
      def of(articles)
        dated = articles.select(&:year)
        { years: years(dated), topics: topics(dated), cells: cells(dated) }
      end

      def years(dated)
        by_year = dated.group_by(&:year)
        first, last = by_year.keys.minmax
        first.nil? ? [] : (first..last).map { { year: it, articles: by_year.fetch(it, []).map(&:id) } }
      end

      def topics(dated)
        means = dated.group_by(&:topic).transform_values { |own| own.sum(&:year).fdiv(own.size) }
        means.map(&:reverse).sort.map { |mean, topic| { topic:, mean: mean.round(1) } }
      end

      def cells(dated)
        dated.group_by { [ it.topic, it.year ] }.map { |(topic, year), own| { topic:, year:, articles: own.map(&:id) } }
      end
    end
  end
end
