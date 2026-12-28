# frozen_string_literal: true

require_relative "text"

module Htmseek
  module Crew
    # An answer to copy. What is not certain is said beside the sentence, since a
    # copy has no colours, and the references are the articles.
    class Markdown
      # @param answer [Answer]
      # @param texts [String] what it was written from: "PubMed abstracts"
      def initialize(answer, texts)
        @answer  = answer
        @texts   = texts
        @numbers = answer.numbers
      end

      # @param question [String]
      # @return [String]
      def text(question)
        parts = @answer.blocks.chunk_while { |one, other| [ one, other ].all? { it.type == "li" } }
        body  = parts.map { |part| part.map { block(it) }.join("\n") }.join("\n\n")
        [ "# #{question}", body, (summary if @answer.statements.any?), *references ].compact.join("\n\n")
      end

      # @return [String] what was checked, in one sentence
      def summary
        stated, supported, corrected, partly, unchecked = @answer.counts.values_at(:stated, :supported, :corrected, :partly, :unchecked)
        parts = [ "#{supported + corrected} of #{Text.plural(stated, 'statement')} #{stated == 1 ? 'was' : 'were'} checked against the sources and supported",
                 ("#{partly} only in part" if partly.positive?), ("#{unchecked} not checked" if unchecked.positive?) ].compact
        "_Written by a language model from #{@texts}. #{parts.join(', ')}._"
      end

      private

      # @param block [Block]
      def block(block)
        text = block.claims.map { [ numbered(it.text), doubt(it) ].compact.join(" ") }.join(" ")
        { "li" => "- #{text}", "h" => "## #{text}" }.fetch(block.type, text)
      end

      # @param text [String] of a claim
      # @return [String] with the numbers of the references in place of the memories
      def numbered(text) = text.gsub(/(?:\[\d+\])+/) { |group| "[#{@numbers.values_at(*group.scan(/\d+/).map(&:to_i)).uniq.sort.join(', ')}]" }

      # @param claim [Claim]
      # @return [String, nil]
      def doubt(claim)
        return if claim.holds? || claim.unknown?

        claim.verdict == "partly" ? "**(only partly supported: #{claim.why.to_s.delete_suffix('.')})**" : "**(not checked)**"
      end

      # @return [Array<String>] a heading and the list, or nothing
      def references
        cards = @answer.sources.uniq { @numbers[it[:id]] } # in the order of their numbers
        return [] if cards.empty?

        [ "## References", cards.each.with_index(1).map { |card, number| "#{number}. #{reference(card)}" }.join("\n") ]
      end

      # @param card [Hash] see Evidence#card
      def reference(card)
        title, venue, year, url = card.values_at(:title, :venue, :year, :url)
        [ title.delete_suffix("."), [ venue, year ].compact.join(", "), url ].compact.join(". ")
      end
    end
  end
end
