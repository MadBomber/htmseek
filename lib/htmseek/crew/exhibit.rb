# frozen_string_literal: true

require_relative "check"
require_relative "remark"
require_relative "citations"
require_relative "../material"

module Htmseek
  module Crew
    # A claim before the skeptic, with all it is held against
    #
    # sources: id or "chart 1" => text; opening: whether it opens the answer; astray: words in it
    # that point to another study, see Answer#astray; check: what the skeptic found, or nil
    Exhibit = Data.define(:claim, :sources, :opening, :astray, :check) do
      def initialize(check: nil, **) = super

      # @return [String] the sources as the skeptic reads them: material, and nothing that it is told
      def texts = Material.mark(sources.map { |id, text| "Source #{id}: #{text}" }.join("\n\n"))

      # Counts are easy to look up
      def hard? = opening || claim.charts.empty?

      # Whether a strict reader has to see it as well
      def review? = opening && check.holds?

      # @param hint [String] what a program sees in the claim
      # @yieldparam message [String] for the skeptic
      # @yieldreturn [String] what it wrote
      # @return [Check, nil] nil when there is no verdict in it
      def examined(hint) = Check.read(yield("#{texts}\n\nClaim: #{claim.plain}#{hint}"), sources)

      # @yieldparam message [String] for a strict reader
      # @yieldreturn [String] what it wrote
      # @return [Exhibit] the same, or with what the reader found
      def reviewed
        fault = Check.fault(yield("#{texts}\n\nSentence: #{claim.plain}")) or return self
        with(check: check.with(verdict: "partly", **fault))
      end

      # @return [Check, nil] of a claim that needs no model: a sentence of the source, word for word
      def copied
        return if opening || astray

        said = Text.plain(claim.plain)
        id   = sources.keys.find { |key| Text.sentences(sources[key]).any? { Text.plain(it) == said } } or return
        Check.new(verdict: "supported", why: nil, fixed: nil, quotes: { id => said }, answers: true, loose: false)
      end

      # @param check [Check]
      # @return [Exhibit] with it; supported in part only when it names the study of the statement before
      def judged(check)
        check = check.with(verdict: "partly", why: "“#{astray}” would be the study of the statement before, and it is another one.") if astray && check.supported?
        with(check:)
      end

      # @param words [String]
      # @param quotes [Hash] source => words copied from it
      # @return [String] the words with their sources: those that were quoted, or all
      def cited(words, quotes = {})
        ids = quotes.empty? ? sources.keys : quotes.keys
        "#{words.sub(/[.!?]\z/, '')} #{ids.map { "[#{it}]" }.join}."
      end

      # @return [String, nil] what the skeptic would say instead, when that is a sentence and another one
      def correction
        words = check.fixed.to_s.gsub(Answer::CITATION, "").strip
        words.sub(/\A\p{Ll}(?=\p{Ll}*\s)/, &:upcase) unless Remark.new(words:).instead_of?(claim.plain, sources.values)
      end

      # @param answer [Answer]
      # @return [Exhibit, nil] the correction in place of the claim, to be checked as strictly
      def rival(answer)
        words = (correction if claim.cited? || opening) or return
        other = answer.claim(cited(words), claim.number)
        with(claim: other, astray: answer.astray(other), check: nil)
      end

      # @param full [String] the claim and what it keeps silent about, see Outcome
      # @param why [String] what was missing, for the reader
      # @return [Exhibit, nil] with that as the sentence to put in its place; nil when it is no longer the same statement
      def completed(full, why)
        with(check: Check.new(verdict: "partly", why:, fixed: full, quotes: {}, answers: true, loose: false)) if Text.akin?(claim.plain, full)
      end

      # @param again [Check] of the rival, which held
      # @return [Hash] the verdict on the claim, see Judgement
      def put_right(again)
        quotes = again.quotes
        { verdict: "corrected", why: check.why, quotes:, text: cited(correction, quotes) }
      end

      # @return [Hash] the verdict on a claim that holds, see Judgement. One without a citation that turns out to have sources gets them.
      def acceptance
        quotes = check.quotes
        words  = claim.plain
        return { verdict: "supported", quotes: } if claim.cited?
        # A quotation can be found for anything, also for "Format: first sentence, then bullets"
        return self.class::BASELESS unless Text.akin?(words, quotes.values.join(" "))

        { verdict: "corrected", why: "It had no source. The skeptic found it.", quotes:, text: cited(words, quotes) }
      end

      # @return [Hash] the verdict on a claim that does not hold and was not put right
      def refusal
        away = opening && !check.answers
        { verdict: away || !claim.cited? ? "unsupported" : check.verdict,
          why: away && check.supported? ? "It is true, but it does not answer the question." : check.why }
      end
    end
    # The verdict on a claim without a source
    Exhibit::BASELESS = { verdict: "unsupported", why: "It has no source." }.freeze
  end
end
