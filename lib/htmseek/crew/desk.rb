# frozen_string_literal: true

require_relative "citations"
require_relative "evidence"
require_relative "words"

module Htmseek
  module Crew
    # What the crew has made of a question so far
    #
    # plan: see Brief#plan; look_again: words the librarian wants searched for as well; pool: the memories found;
    # charts: those drawn; earlier: cards of kept answers; answer: Answer or nil; verdicts: claim number => see Answer#judge;
    # unanswered: what held up does not answer the question; network: the robots; state:, message: how it ended;
    # words: of the collection's domain
    Desk = Struct.new(:plan, :look_again, :pool, :charts, :earlier, :answer, :verdicts, :unanswered, :network, :state, :message, :words) do
      def initialize(**given) = super(pool: Pool.new, charts: [], earlier: [], verdicts: {}, state: "working", words: Words.new(Core::GENERAL), **given)

      # For error messages: not all that it holds
      def inspect = "#<#{self.class} #{state}>"

      # Puts something in the memory that the robots share
      def share(key, value) = network&.memory&.set(key, value)

      # @return [String, nil] the run's name in RunLog
      def run_id = network&.memory&.get(:run_id)

      def look_again!(words) = self.look_again = words

      # @param claim [Integer] its number
      # @param given [Hash] verdict:, why:, quotes:, text: see Answer#judge
      def verdict!(claim, **given) = verdicts[claim] = given

      # What held up does not answer the question
      def unanswered! = self.unanswered = true

      # Applies the verdicts there are; a claim without one stays unchecked
      def judge!
        share(:verdicts, verdicts)
        return unless answer

        answer.judge(verdicts, chart_facts)
        answer.say_unknown if answerless? && !answer.unknown?
      end

      # @param text [String] as the writer wrote it
      # @param only [Integer, nil] see Answer#initialize
      def answer!(text, only: nil)
        self.answer = Answer.new(text, pool:, only:, words:, charts: charts.map(&:number))
        share(:draft, text)
      end

      # @return [Hash{Integer => String}] what each chart says, by its number
      def chart_facts = charts.to_h { [ it.number, "#{it.title}. #{it.facts}" ] }

      # @return [Array<Chart>] those the answer uses
      def cited_charts
        used = answer&.claims.to_a.flat_map(&:charts)
        charts.select { used.include?(it.number) }
      end

      # @return [Array<Chart>] the analyst's, and those of the cataloguer that the answer uses
      def shown_charts
        cited = cited_charts
        charts.select { it.by == "analyst" || cited.include?(it) }
      end

      # An answer that cites charts only rests on the articles they count
      def answer_card
        card = answer.to_h
        card[:article_ids].any? ? card : card.merge(article_ids: cited_charts.flat_map(&:article_ids).uniq)
      end

      # @param asked [String] the question
      # @return [Array<Hash>] cards of the best memories, those the answer cites first
      def evidence(asked)
        cited = answer&.cited_ids.to_a
        pool.best(40).map { it.card(asked).merge(cited: cited.include?(it.id)) }.partition { it[:cited] }.flatten(1)
      end

      def finish(state, message = nil)
        self.state   = state
        self.message = message
      end

      private

      # Whether nothing that is left says what was asked
      def answerless? = unanswered || (answer.empty? && answer.removed.any?)
    end
  end
end
