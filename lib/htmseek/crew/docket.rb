# frozen_string_literal: true

require_relative "exhibit"
require_relative "mentions"

module Htmseek
  module Crew
    # What there is to check in the answer of a run, and what it is held against
    class Docket
      # @param run [Run]
      def initialize(run) = @run = run

      def inspect = "#<#{self.class}>"

      # Nothing can prove what the memory lacks: that stays unchecked
      #
      # @return [Array<Claim>] those without a verdict, the opening last
      def waiting
        claims = answer&.statements.to_a.reject { it.lack? || verdicts.key?(it.number) }
        claims.sort_by { opening?(it) ? 1 : 0 }
      end

      def opening?(claim) = claim == answer.opening

      # @return [Boolean] whether a claim has a number that none of its sources has
      def strange?(claim) = answer.strange_numbers(claim, @run.chart_facts).any?

      # Whether a claim is a count and nothing else: it cites charts only, and every number and every name in it is in
      # them. A program counted, and a chart is there only when the question asked for a count or a list.
      #
      # @return [Boolean]
      def counted?(claim)
        charts = claim.charts
        return false unless charts.any? && claim.cites.empty? && !strange?(claim)

        said = " #{Text.plain(@run.chart_facts.values_at(*charts).join(' '))} "
        Mentions.new(@run.data).named_in(claim.plain).all? { said.include?(" #{Text.plain(it)} ") }
      end

      # Whether the opening was struck out, or says that there is no answer
      def opening_fell?
        opening = answer.opening or return false
        verdict = verdicts.dig(opening.number, :verdict)
        answer.unknown? || !(verdict.nil? || HELD.include?(verdict))
      end

      # @return [Array<String>] the statements that held up, as they will be shown
      def sound
        held = verdicts.select { |_, given| HELD.include?(given[:verdict]) }
        answer.statements.filter_map { |claim| held[claim.number]&.then { it[:text] || claim.text } }
      end

      # @return [Exhibit]
      def exhibit(claim, opening: opening?(claim)) = Exhibit.new(claim:, sources: sources_of(claim), opening:, astray: answer.astray(claim))

      # What a claim is held against: what it cites, or for one that cites nothing, all that the answer cites
      #
      # @return [Hash{Integer, String => String}]
      def sources_of(claim)
        from  = claim.cited? ? [ claim ] : answer.claims
        facts = @run.chart_facts
        memories(from.flat_map(&:cites).uniq, from.map(&:plain).join(" ")).merge(from.flat_map(&:charts).to_h { [ "chart #{it}", facts[it] ] })
      end

      # What a program sees in a claim, and for the opening what it has to answer. Not for a count: asked about it, the
      # model finds that "in articles about a disease" is not "in people with it", and the leader of the list is struck out.
      #
      # @param exhibit [Exhibit]
      # @return [String]
      def hint(exhibit)
        claim, opening, astray = exhibit.to_h.values_at(:claim, :opening, :astray)
        odd = answer.strange_numbers(claim, @run.chart_facts)
        [ ("\nNo source has the number #{Text.list(odd)}." if odd.any?),
          ("\n“#{astray}” would be another study, that of the statement before. In fixed, name who was studied instead." if astray),
          ("\n\n#{@run.words.put(Skeptic::ANSWERS, question: @run.asked)}" if opening && !counted?(claim)) ].join
      end

      private

      def answer   = @run.answer
      def verdicts = @run.verdicts

      # @param wanted [String] what is held against them
      # @return [Hash{Integer => String}] the texts of six at most, one for each article: see Evidence#reading
      def memories(ids, wanted) = ids.map { @run.pool[it] }.uniq(&:source_id).first(6).to_h { [ it.id, it.reading(wanted) ] }
    end
  end
end
