# frozen_string_literal: true

require_relative "check"

module Htmseek
  module Crew
    # What stands where the skeptic's corrected sentence goes, read for whether it is one. A model
    # sometimes writes a remark about the claim there, "— (claim matches source: …)", and approves
    # of it when it is asked again. So a program tells them apart, and in doubt it is a remark:
    # the claim then keeps its own words and its verdict.
    #
    # words: without citations
    class Remark
      # Words that open by speaking about the claim, or by saying that there is nothing to put right
      OPENS = /\A[^\p{L}\p{N}]*(?:
        (?:(?:the|this|that)\s+)?claim\b
        | (?:(?:the|this|that)\s+)?(?:statement|sentence)\s+(?:is|was|matches|agrees|holds|stands|needs|already|accurately|correctly|fully)\b
        | no\s+(?:change|correction|fix|edit|revision|rewrite)s?\s*(?:(?:is|are|was|were)\s+)?(?:needed|required|necessary|made|warranted|[^\p{L}\p{N}\s]|\z)
        | (?:already|fully)\s+(?:correct|accurate|supported)\b
        | (?:correct|accurate|fine|ok|okay|supported|keep|leave|kept|left)\s+(?:it\s+)?as\s+(?:is|it\s+is|written|stated)\b
        | as\s+(?:is|written|stated)\s*(?:[^\p{L}\p{N}\s]|\z)
        | (?:match(?:es|ed)?|agrees\s+with|consistent\s+with|same\s+as|identical\s+to)\s+(?:the\s+|its\s+)?(?:source|claim|original|sentence|statement)\b
        | (?:note|remark|comment)\s*[:—–-]
      )/ix
      # The same anywhere in it: "…, so the claim matches the source"
      SPOKEN = /\b(?:claim|statement|sentence)\s+(?:(?:already|fully|accurately|correctly|exactly)\s+)?
                (?:match(?:es|ed)?|agrees|is\s+(?:already\s+|fully\s+)?(?:supported|correct|accurate|fine|unchanged|verbatim))\b
                |\bmatch(?:es|ed)?\s+(?:the\s+|its\s+)?(?:source|claim|original)\b/ix

      # @return [String] as it was written, without citations
      attr_reader :words
      # @return [String] the words in no bracket: what is in brackets is no part of the sentence
      attr_reader :outside
      # @return [Array<String>] what stands in each of the outermost brackets
      attr_reader :groups

      # @param text [String] a statement with its citations
      # @return [Remark]
      def self.in(text) = new(words: text.to_s.gsub(Answer::CITATION, "").gsub("**", "").strip)

      # @param words [String] without citations
      def initialize(words:)
        @words   = words
        brackets = Brackets.new(words)
        @outside = brackets.outside
        @groups  = brackets.groups
      end

      # Fewer words than a sentence has
      def short? = words.split.size < 4

      # Brackets, and next to nothing outside of them
      def hollow? = groups.any? && (Text.plain(outside).split.size < 2 || outside.match?(Reading::EMPTY))

      # Whether it speaks about the claim, in brackets or in none
      def about? = words.match?(SPOKEN) || [ outside, *groups ].any? { it.match?(OPENS) }

      # @param claim [String] without citations
      # @return [Boolean] whether they differ only in what is in brackets
      def echo?(claim) = Text.plain(outside) == Text.plain(Brackets.new(claim).outside)

      # @param claim [String] what the skeptic was to put right, without citations
      # @return [Boolean] whether this is no other sentence to show in its place
      def instead_of?(claim) = short? || hollow? || about? || echo?(claim)

      # A page that was written does not say where the words of a corrected statement are from: the
      # skeptic, the claim itself with the source it lacked, or a new opening. Only the first can be a
      # remark, so a short sentence and one that is the claim's own are let be.
      #
      # @param was [String] what the statement said before, without citations
      # @return [Boolean] whether a statement that was shown as corrected is a remark
      def shown_for?(was) = Text.plain(words) != Text.plain(was) && (hollow? || about? || echo?(was))
    end

    # The brackets in a line, read once from left to right: round, square or curly, and of any depth.
    # One that is not closed goes on to the end. One that closes without having opened began before
    # the first word, as in "(it says p < 0.05) and no more)" from a model that lost count.
    class Brackets
      OPENING = "([{（［"
      CLOSING = ")]}）］"

      # @return [String] the words in no bracket, a space where one was
      attr_reader :outside
      # @return [Array<String>] the words in each of the outermost brackets
      attr_reader :groups

      # @param words [String]
      def initialize(words)
        @outside = +""
        @groups  = []
        @depth   = 0
        words.to_s.each_char { read(it) }
      end

      private

      def read(char)
        step = OPENING.include?(char) ? 1 : -CLOSING.count(char)
        return here << char if step.zero?

        step.positive? ? open : close
        here << " "
      end

      # Where a letter goes: outside, or into the bracket it is in
      def here = @depth.zero? ? @outside : @groups.last

      def open
        @groups << +"" if @depth.zero?
        @depth += 1
      end

      def close
        return @depth -= 1 if @depth.positive?

        @groups << @outside
        @outside = +""
      end
    end
  end
end
