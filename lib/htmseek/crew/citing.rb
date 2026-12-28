# frozen_string_literal: true

require_relative "evidence"

module Htmseek
  module Crew
    # A citation in a sentence: the number of a memory, or of a chart
    Mark = Data.define(:id, :chart) do
      # @param group [String] "[12, chart 1]"
      # @return [Array<Mark>]
      def self.in(group) = group.scan(/(chart\s*)?#?(\d+)/i).map { |chart, id| new(id: id.to_i, chart: !chart.nil?) }

      # @return [Integer, String] 12 or "chart 1"
      def name = chart ? "chart #{id}" : id
      def to_s = "[#{name}]"
    end

    # What a verdict says about a claim. text: of a corrected claim, with citations
    Judgement = Data.define(:verdict, :why, :quotes, :text) do
      def initialize(verdict:, why: nil, quotes: {}, text: nil) = super

      def corrected? = verdict == "corrected"

      # A number that is in no source stays a flaw, whatever the skeptic says
      #
      # @param claim [Claim]
      # @param citing [Citing]
      # @param facts [Hash{Integer => String}] what each chart says
      # @return [Claim] with this verdict, in other words when it was put right
      def on(claim, citing, facts)
        made = corrected? ? citing.claim(text, claim.number).with(was: claim.text) : claim
        odd  = citing.strange_numbers(made, facts)
        return made.with(verdict:, why:, quotes:) if odd.empty? || verdict == "unsupported"

        claim.with(verdict: "partly", why: corrected? ? why : "#{Text.list(odd)} #{odd.one? ? 'is' : 'are'} not in what it cites.")
      end
    end

    # The citations of one answer, held against the memories and charts there are
    class Citing
      # Words that point to a study instead of naming who was studied
      POINTS = /\b(?:(?:in|of|from)\s+)?(?:that|this|the\s+same)\s+(?:\w+\s+)?(?:trial|study|cohort|programme|program|group|analysis|report)\b|\Athe\s+(?:trial|study|authors?)\b/i

      # What was cited and is not there
      attr_reader :dropped

      # @param pool [#[]] gives the Evidence with an id, or nil: that citation is dropped
      # @param charts [Array<Integer>] numbers of the charts there are
      # @param numbered [Regexp] names that a number is a part of, see Briefing
      def initialize(pool, charts, numbered = Numbers::NAMED)
        @pool     = pool
        @charts   = charts
        @numbered = numbered
        @dropped  = []
      end

      # @param text [String] Markdown
      # @return [Array<Block>] its claims, numbered from 1
      def blocks(text)
        number = 0
        blocks = Block.split(text).map { |type, line| Block.new(type:, claims: Text.sentences(line).map { claim(it, number += 1) }) }
        blocks.map { |block| block.change { it unless it.plain.match?(/\A\W*\z/) } }.reject(&:empty?)
      end

      # @param text [String] with citations
      # @return [Claim] as if the writer had written it
      def claim(text, number)
        marks = []
        text  = text.gsub(Answer::CITATION) { |group| known(group).each { marks << it }.join }
        charts, cites = marks.uniq.partition(&:chart).map { |some| some.map(&:id) }
        Claim.new(number:, text: text.gsub(/\s+([.,;:])/, '\1').squeeze(" ").strip, cites:, charts:, status: status(cites))
      end

      # @param facts [Hash{Integer => String}] what each chart says
      # @return [Array<String>] the numbers in a claim that none of its sources has
      def strange_numbers(claim, facts = {}) = claim.numbers_beyond(said_in_sources(claim, facts), @numbered)

      # Each sentence is true of its own source, but "in that trial" ties it to the one before
      #
      # @param before [Array<Claim>] the claims in front of it
      # @return [String, nil] the words that point to a study other than the one it cites
      def astray(claim, before)
        words = claim.plain[POINTS] or return
        last  = before.reverse.find(&:cited?) or return
        words unless articles(claim).intersect?(articles(last))
      end

      # @return [Hash] a claim for the page, each citation with the sentence that this claim rests on, not another claim's
      def card(claim) = claim.to_h.merge(quotes: claim.cites.to_h { [ it, passage(claim, it) ] })

      private

      # @return [Array<Mark>] those of a group that there are; the others are noted
      def known(group)
        here, gone = Mark.in(group).partition { there?(it) }
        @dropped |= gone.map(&:name)
        here
      end

      def there?(mark)
        id = mark.id
        mark.chart ? @charts.include?(id) : @pool[id]
      end

      # @return [String] all that the sources of a claim say
      def said_in_sources(claim, facts)
        cites, charts = claim.to_h.values_at(:cites, :charts)
        [ *cites.map { @pool[it].all_said(claim.plain) }, *facts.values_at(*charts) ].join(" ")
      end

      # @return [String] the weakest status of what is cited
      def status(cites) = cites.map { @pool[it].status }.max_by { HTM::Epistemics::STATUSES.index(it) } || "inferred"

      def articles(claim) = claim.cites.map { @pool[it].source_id } + claim.charts.map { "chart #{it}" }

      def passage(claim, id)
        source  = @pool[id]
        article = source.article_id
        source.passage(claim.plain, claim.quote_of(id) { @pool[it]&.article_id == article })
      end
    end
  end
end
