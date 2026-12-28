# frozen_string_literal: true

require "forwardable"
require_relative "evidence"
require_relative "words"
require_relative "talk"
require_relative "block"
require_relative "citing"
require_relative "references"
require_relative "markdown"

module Htmseek
  module Crew
    # Verdicts of a claim that its sources say
    HELD = %w[supported corrected].freeze

    # One sentence of an answer
    #
    # text: with its citations in place, one memory each ("[12][15] [chart 1]")
    # verdict: supported; corrected (the skeptic put it right, and that was checked as well; was: what it said before);
    #   partly; unsupported; or nil while nobody has checked it
    # quotes: memory id => the words in it that the skeptic found to say this
    # status:  the weakest status of what it cites, in HTM's words; inferred when it cites nothing
    Claim = Data.define(:number, :text, :cites, :charts, :verdict, :why, :status, :was, :quotes) do
      def initialize(**given) = super(verdict: nil, why: nil, status: nil, was: nil, quotes: {}, **given)

      def cited? = cites.any? || charts.any?
      # Checked against its sources, and they say it
      def holds? = HELD.include?(verdict)
      # Without its citations and its asterisks: what it says
      def plain  = text.gsub(Answer::CITATION, "").gsub("**", "").squeeze(" ").gsub(/ (?=[.,;:])/, "").strip
      # Whether it says what the memory lacks, which no source can prove
      def lack?  = plain.match?(Answer::LACK)
      # Whether it is the sentence that is ours
      def unknown? = plain == Answer::UNKNOWN

      # @param id [Integer] of a memory
      # @yieldparam other [Integer] id of another one that was quoted
      # @yieldreturn [Boolean] whether it is of the same article
      # @return [String, nil] the words copied from the memory or, when there are none, from its article
      def quote_of(id) = quotes[id] || quotes.find { |other, _| yield other }&.last

      # @param said [String] all that its sources say
      # @param numbered [Regexp] see Briefing
      # @return [Array<String>] the numbers in it that are not there; none when it cites nothing
      def numbers_beyond(said, numbered = Numbers::NAMED) = cited? ? Text.numbers(plain, numbered) - Text.numbers(said, numbered) - Text.spelled(said) : []

      # @param chart [Integer] its number
      # @return [Claim] with this chart as its source, unless it has one or can have none
      def resting_on(chart)
        cited? || lack? ? self : with(text: text.sub(/(?<stop>[.!?]?)\z/, " [chart #{chart}]\\k<stop>"), charts: [ chart ])
      end
    end

    # What the writer wrote, taken apart into sentences whose citations can be
    # checked. Nothing here asks a model.
    class Answer
      CITATION = /\[\s*(?:chart\s*)?#?\d+(?:\s*[,;]\s*(?:chart\s*)?#?\d+)*\s*\]/i
      UNKNOWN  = "The memory does not answer this."
      LACK     = /\A\W*(?:(?:the|these|this|those|available|provided|given)\s+){0,3}(?:memor(?:y|ies)|sources?|articles?|evidence|abstracts?)\s+(?:here\s+|available\s+)?
                  (?:do(?:es)?\s+not|don't|doesn't|cannot|can't|did\s+not|lacks?|(?:is|are|has|have|gives?|says?|contains?|offers?)\s+(?:no|not|nothing)\b)
                 |\A\W*(?:no|none\s+of\s+the|there\s+(?:is|are)\s+no)\s+(?:\w+\s+){0,2}(?:memor(?:y|ies)|sources?|articles?|evidence|stud(?:y|ies)|information|data)\b/ix
      # "Answer:" in front of the answer
      LABEL    = /\A\W*(?:short\s+)?answer\W*:\W*\s*/i

      extend Forwardable

      class << self
        extend Forwardable

        def_delegators "Htmseek::Crew::Talk", :rambling?, :sober
      end

      attr_reader :blocks, :removed

      def_delegators :@citing, :claim, :dropped, :strange_numbers
      def_delegators :references, :cited_ids, :article_ids, :numbers, :sources

      # @param text [String] Markdown: paragraphs, lists, headings and bold
      # @param pool [#[]] gives the Evidence with an id, or nil: that citation is dropped
      # @param charts [Array<Integer>] numbers of the charts there are
      # @param only [Integer, nil] the one chart the writer was given, and nothing else: each sentence rests on it
      # @param words [Words] of the collection's domain
      def initialize(text, pool:, charts: [], only: nil, words: Words.new(Core::GENERAL))
        @pool    = pool
        @words   = words
        @citing  = Citing.new(pool, charts, words.briefing.numbered)
        @removed = []
        @blocks  = @citing.blocks(text.to_s.sub(LABEL, ""))
        change { it.resting_on(only) } if only
        say_unknown if opening&.lack?
      end

      def claims      = blocks.flat_map(&:claims)
      def opening     = blocks.first&.claims&.first
      def empty?      = claims.empty?
      # Whether the answer is that the memory has none
      def unknown?    = opening&.unknown? == true
      # All there is to check: not the sentence that is ours
      def statements  = claims.reject(&:unknown?)

      # Takes the skeptic's verdicts. A claim it put right is replaced, one that
      # its sources support in part is marked, one they do not support goes.
      #
      # @param verdicts [Hash{Integer => Hash}] claim number => { verdict:, why:, quotes:, text: of a corrected claim, with citations }
      # @param facts [Hash{Integer => String}] what each chart says
      # @return [self]
      def judge(verdicts, facts = {})
        change { |claim| verdicts[claim.number]&.then { Judgement.new(**it).on(claim, @citing, facts) } || claim }
        gone = claims.select { it.verdict == "unsupported" }
        @removed.concat(gone)
        change { it unless gone.include?(it) }
      end

      # Puts a sentence of our own where the opening was, since nothing answers the question
      def say_unknown
        say = Claim.new(number: 0, text: UNKNOWN, cites: [], charts: [], status: "inferred")
        # "No memory reports it" is the same again, and nothing can be held against it
        change { it unless it.lack? }
        @blocks = [ Block.new(type: "p", claims: [ say ]), *blocks ]
        self
      end

      # @param claim [Claim]
      # @return [String, nil] the words that point to a study other than the one it cites, see Citing#astray
      def astray(claim) = @citing.astray(claim, claims.take_while { it.number != claim.number })

      # What became of the statements. "stated" are all that are shown.
      #
      # @return [Hash{Symbol => Integer}]
      def counts
        verdicts = statements.map(&:verdict)
        told     = { supported: "supported", corrected: "corrected", partly: "partly", unchecked: nil }
        { stated: verdicts.size, **told.transform_values { verdicts.count(it) }, removed: removed.size }
      end

      # @return [Hash] for the page
      def to_h
        { blocks: blocks.map { { type: it.type, claims: cards(it.claims) } }, removed: cards(removed), dropped:,
          sources:, numbers:, article_ids:, counts:, unknown: unknown? }
      end

      # @param question [String]
      # @return [String] see Markdown
      def markdown(question) = Markdown.new(self, @words.texts).text(question)

      private

      def references    = References.new(claims, @pool)
      def cards(claims) = claims.map { @citing.card(it) }

      # Puts other claims in place of these. A block without any goes.
      def change(&)
        @blocks = blocks.map { |block| block.change(&) }.reject(&:empty?)
        self
      end
    end
  end
end
