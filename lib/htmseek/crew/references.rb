# frozen_string_literal: true

module Htmseek
  module Crew
    # What an answer cites, all of it once
    class References
      # @param claims [Array<Claim>]
      # @param pool [#[]] gives the Evidence with an id
      def initialize(claims, pool)
        @claims = claims
        @pool   = pool
      end

      def cited_ids   = @claims.flat_map(&:cites).uniq
      def article_ids = cited_ids.filter_map { @pool[it]&.article_id }.uniq

      # The number of each cited memory, the same on the page, in its list and
      # in the Markdown: memories of one article share one
      #
      # @return [Hash{Integer => Integer}] memory id => number
      def numbers
        articles = Hash.new { |hash, key| hash[key] = hash.size + 1 }
        cited_ids.to_h { [ it, articles[@pool[it].source_id] ] }
      end

      # @return [Array<Hash>] every cited memory
      def sources = @claims.each_with_object({}) { |claim, found| claim.cites.each { found[it] ||= @pool[it].card(claim.plain) } }.values
    end
  end
end
