# frozen_string_literal: true

module Htmseek
  class Observatory
    # The charts about what the articles say, which need their embeddings
    class Meaning
      SHARED = 4 # entities told of two topics

      # @param slice [Slice]
      # @param field [Layout::Field]
      def initialize(slice, field)
        @slice = slice
        @field = field
      end

      # @return [Hash] points: where each article is; agree: share of articles
      #   whose nearest in meaning, of all there are, is of their topic; faithful: see Layout.faithful
      def map
        placed, without = @slice.articles.partition { spots.key?(it.id) }
        { points: placed.map { point(it) }, without: without.size, faithful: @field.faithful.round(2), agree: agreement(placed) }
      end

      # @return [Hash] topics: ids, alike ones side by side; cells: mean cosine of
      #   an article of one topic and an article of the other
      def likeness
        groups = @slice.topics.to_h { [ it.id, it.article_ids & spots.keys ] }.reject { |_topic, own| own.empty? }
        cells  = between(groups)
        { topics: Layout.seriate(groups.keys) { |one, other| cells[[ one, other ].minmax] },
          cells: cells.merge(within(groups)).map { |ends, value| cell(ends, value) } }
      end

      private

      def spots = @field.spots

      # @return [Hash] an article on the map
      def point(article)
        id, title, date, journal, topic = article.to_h.values_at(:id, :title, :date, :journal, :topic)
        across, up = spots[id]
        { article: id, title:, year: date&.year, journal:, topic:, x: across, y: up }
      end

      # @param placed [Array<Dataset::Article>]
      # @return [Float, nil] nil when no article has a nearest
      def agreement(placed)
        topics = @slice.dataset.articles.to_h { [ it.id, it.topic ] }
        pairs  = placed.map(&:id).map { topics.values_at(it, @field.nearest(it, among: topics.keys)) }.select(&:last)
        pairs.count { |own, near| own == near }.fdiv(pairs.size).round(2) if pairs.any?
      end

      # @param groups [Hash{Integer => Array<Integer>}] articles of each topic
      # @return [Hash{Array(Integer, Integer) => Float}] mean cosine of each two topics
      def between(groups)
        groups.to_a.combination(2).to_h { |(one, mine), (other, theirs)| [ [ one, other ], @field.mean(mine, theirs) ] }
      end

      # @return [Hash{Array(Integer, Integer) => Float}] mean cosine inside each topic
      def within(groups)
        groups.reject { |_topic, own| own.one? }.to_h { |topic, own| [ [ topic, topic ], @field.mean(own, own) ] }
      end

      def cell(ends, value)
        one, other = ends
        { a: one, b: other, value: value.round(3), shared: one == other ? [] : in_both(ends) }
      end

      # @param topics [Array(Integer, Integer)]
      # @return [Array<String>] entities that both topics name and that are not everywhere
      def in_both(topics)
        both = @slice.namings.select { |naming| !@slice.everywhere?(naming.size) && (topics - naming.articles.map(&:topic)).empty? }
        both.max_by(SHARED, &:rank).map(&:name)
      end
    end
  end
end
