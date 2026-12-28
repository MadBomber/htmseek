# frozen_string_literal: true

module Htmseek
  class Search
    # One row of a recall, as the page needs it. A memory that holds a text, or
    # a part of one, is shown as its article: the best of them stands for the
    # others, and says what it has of the text.
    class Row
      PASSAGE = 320 # characters

      # @param row [Hash{String => Object}] raw and explained
      # @param article [Dataset::Article] that the memory is from
      # @param data [Dataset]
      def initialize(row, article, data)
        @row     = row
        @article = article
        @data    = data
        @explain = row["explain"].to_h
      end

      # @return [Array<Row>] one for each article with the text; none for a memory that is no
      #   article's, or came after the articles were read
      def self.of(row, data)
        node = row["id"]
        data.proposition(node) ? [ new(row, data.article_of(node), data) ] : data.articles_of(node).map { new(row, it, data) }
      end

      # @return [Array] equal for two rows that are shown as one
      def thing = @thing ||= fact ? [ "proposition", fact.id ] : [ "article", @article.id ]

      # @return [Hash] stands_for: what else was found and is not listed
      def brief
        kind, id = thing
        title    = @article.title
        {
          id:, kind:, text: fact&.text || title, **passage, article_id: @article.id, title:, year: @article.year, venue: @article.venue,
          match: @row["match_type"], searches: @explain["searches"].to_h.transform_values { searched(it) },
          points: points(@explain["rrf_score"]), relevance: rounded(@row["relevance"], 2), adjusted: adjustment(@row["rerank_factor"]), stands_for:
        }
      end

      private

      def fact = @data.proposition(@row["id"])

      # @return [Hash] passage: the part of the text that was found, when it is not all in one memory
      def passage
        return {} if fact || @article.node_ids.one?

        { passage: Described::Row.below(@article.title, @row["content"].to_s).truncate(PASSAGE, separator: " ", omission: " …") }
      end

      # @return [Array<Hash>] kind: and id: of what HTM took together with it
      def stands_for
        others = Array(@row["collapsed"]).flat_map { self.class.of(it, @data) }.map(&:thing)
        (others.uniq - [ thing ]).map { |kind, id| { kind:, id: } }
      end

      # What one of the searches gave the memory
      def searched(one)
        rank, score, share = one.values_at("rank", "score", "rrf_term")
        { rank:, score: rounded(score, 4), points: points(share) }
      end

      def rounded(number, digits) = number&.to_f&.round(digits)

      # Shares of a ranking are small: they are shown in thousandths
      def points(share) = share&.*(1000)&.round(2)

      # @return [Float, nil] in percent, up or down
      def adjustment(factor) = factor&.then { ((it - 1) * 100).round(1) }
    end
  end
end
