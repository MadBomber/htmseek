# frozen_string_literal: true

require_relative "check"

module Htmseek
  module Crew
    # What stands where the skeptic's corrected sentence goes, read for whether it is one. Remarks have
    # a line of their own (Skeptic::PROMPT), and this is the second guard: a model sometimes writes one there all the same,
    # "— (claim matches source: …)", and approves of it when it is asked again. So a program tells them
    # apart, and in doubt it is a remark: the claim then keeps its own words and its verdict.
    #
    # words: without citations
    class Remark
      # How a claim is said to be right. Nothing else that is said of a claim makes a remark:
      # "The claim that exercise helps was not tested" is a sentence.
      AGREES = /(?:matches|agrees|stands|holds|is\s+(?:already\s+|fully\s+)?(?:supported|correct|accurate|fine|unchanged|verbatim))/i
      # Words that open by saying that the claim is right, or that there is nothing to put right
      OPENS = /\A[^\p{L}\p{N}]*(?:
        (?:(?:the|this|that)\s+)?(?:claim|statement|sentence|wording)\s+#{AGREES}\b
        | (?:yes|correct|right|true|agreed|confirmed|verified)\s*[,:;.!—–]
        | (?:verified|checked|confirmed)\s+(?:against|with|in)\s+(?:the\s+|its\s+)?sources?\b
        | (?:this|that|it)\s+is\s+(?:(?:already|fully)\s+(?:correct|accurate|right|supported|verbatim)|correct|accurate|right|verbatim)\b
        | (?:the\s+|its\s+)?sources?\s+(?:\d+\s+)?(?:says?|states?|supports?|confirms?)\s+(?:exactly\s+|precisely\s+|just\s+)?(?:this|so)\b
        | no\s+(?:change|correction|fix|edit|revision|rewrite)s?\s*(?:(?:is|are|was|were)\s+)?(?:needed|required|necessary|made|warranted|[^\p{L}\p{N}\s]|\z)
        | nothing\s+to\s+(?:fix|correct|change)\b
        | (?:already|fully)\s+(?:correct|accurate|supported)\b
        | (?:correct|accurate|fine|ok|okay|supported|keep|leave|kept|left)\s+(?:it\s+)?as\s+(?:is|it\s+is|written|stated)\b
        | as\s+(?:is|written|stated)[^\p{L}\p{N}]*\z
        | (?:matches|agrees\s+with|consistent\s+with|same\s+as|identical\s+to)\s+(?:the\s+|its\s+)?(?:source|claim|sentence|statement)\b
      )/ix
      # The same anywhere in it: "…, so the claim matches the source"
      SPOKEN = /\bclaim\s+(?:(?:already|fully|accurately|correctly|exactly)\s+)?#{AGREES}\b|\bmatches\s+(?:the\s+|its\s+)?(?:source|claim)\b/ix
      # What is added to the claim's own words to say where they are from: ", as the source says"
      SOURCED = /(?:\bas\s+(?:the\s+|its\s+)?sources?\s+(?:says?|states?|reports?|shows?)|\b(?:per|according\s+to)\s+(?:the\s+|its\s+)?sources?)[^\p{L}\p{N}]*\z/i
      NUMBER = /\d+(?:[.,]\d+)*/

      # @return [String] as it was written, without citations
      attr_reader :words
      # @return [String] the words in no bracket: what is in brackets is no part of the sentence
      attr_reader :outside
      # @return [Array<String>] what stands in each of the outermost brackets
      attr_reader :groups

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

      # The claim's own words with other brackets: "(as the source says)" is a remark. Two things make it a
      # correction. A number in them that the claim has not, "(31 articles)" for "(34 articles)"; whether a source
      # has that number is checked later, see Judgement#on. Or words of the source in place of the claim's,
      # "(in children)" for "(in adults)".
      #
      # @param claim [String] without citations
      # @param texts [Array<String>] the sources
      # @return [Boolean] whether they differ only in what is in brackets, and in nothing that puts it right
      def echo?(claim, texts = [])
        other = Brackets.new(claim)
        own   = Text.plain(other.outside)
        [ outside, outside.sub(SOURCED, "") ].any? { Text.plain(it) == own } && (groups.join(" ").scan(NUMBER) - claim.scan(NUMBER)).empty? && !swapped?(other.groups, texts)
      end

      # @param before [Array<String>] what stands in the claim's brackets
      # @param texts [Array<String>] the sources
      # @return [Boolean] whether as many brackets hold something else, each new one what a source says word for word
      def swapped?(before, texts)
        fresh, old = [ groups, before ].map { |list| list.map { Text.plain(it) } }
        added = fresh - old
        fresh.size == old.size && added.any? && added.all? { |words| !words.empty? && texts.any? { " #{Text.plain(it)} ".include?(" #{words} ") } }
      end

      # @param claim [String] what the skeptic was to put right, without citations
      # @param texts [Array<String>] the sources it was held against
      # @return [Boolean] whether this is no other sentence to show in its place
      def instead_of?(claim, texts = []) = short? || hollow? || about? || echo?(claim, texts)
    end

    # The brackets in a line, read once from left to right: round, square, curly or those of other scripts, and of any depth.
    # One that is not closed goes on to the end. One that closes without having opened, after
    # another bracket, began before the first word: "(it says p < 0.05) and no more)" is from a
    # model that lost count. It is no bracket without one before it, after one letter or a number as in
    # "a) strength and 2) balance", or in a line that began with a word: "Drug (10 mg) helped, p < 0.05)".
    class Brackets
      OPENING = "([{（［【〔⟨"
      CLOSING = ")]}）］】〕⟩"
      # What stands before the bracket of a list: seen in the last letters only, so that a long line is not read again for each
      MARKER  = /\s(?:\p{L}|\d{1,3})\z/

      # @return [String] the words in no bracket, a space where one was
      attr_reader :outside
      # @return [Array<String>] the words in each of the outermost brackets
      attr_reader :groups

      # @param words [String]
      def initialize(words)
        @outside = +""
        @groups  = []
        @depth   = 0
        @worded  = false # whether a word stood before the first bracket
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
        @worded = @outside.match?(/\p{L}/) if @groups.empty?
        @groups << +"" if @depth.zero?
        @depth += 1
      end

      def close
        return @depth -= 1 if @depth.positive?
        return if @groups.empty? || @worded || " #{@outside[-4..] || @outside}".match?(MARKER)

        @groups << @outside
        @outside = +""
      end
    end
  end
end
