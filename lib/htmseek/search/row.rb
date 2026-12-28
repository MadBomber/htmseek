# frozen_string_literal: true

module Htmseek
  class Search
    # One row of a recall, as the page needs it
    class Row
      # @param row [Hash{String => Object}] raw and explained
      # @param data [Dataset]
      def initialize(row, data)
        @row     = row
        @data    = data
        @explain = row["explain"].to_h
      end

      # @return [Hash, nil] nil for a memory that is no article's, or came after the articles were read
      def brief
        id      = @row["id"]
        article = @data.article_of(id) or return
        {
          id:, **memory(id), article_id: article.id, title: article.title, year: article.year, journal: article.journal, match: @row["match_type"],
          searches: @explain["searches"].to_h.transform_values { searched(it) },
          points: points(@explain["rrf_score"]), relevance: rounded(@row["relevance"], 2),
          adjusted: adjustment(@row["rerank_factor"]), stands_for: Array(@row["collapsed"]).map { it["id"] }
        }
      end

      private

      def memory(id)
        article = @data.article(id)
        article ? { kind: "article", text: article.title } : { kind: "proposition", text: @data.proposition(id).text }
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
