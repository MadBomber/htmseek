# frozen_string_literal: true

module Htmseek
  class ResultSet
    # A filter that would narrow the set well. of - what the value is of, for people
    Suggestion = Value.define(:text, :of, :count, :filter)

    # Chosen from the counts that are there, so they cost nothing
    class Suggestions
      MOST     = 5
      OF_ONE   = 2    # at most of one facet, vocabulary or type
      FEWEST   = 3    # documents
      SHARE    = 0.6  # of the total, at most
      BEST     = 1.0 / 3

      # @param counts [Counts]
      # @param total [Integer] of the set
      def initialize(counts, total)
        @counts = counts
        @total  = total
      end

      # What is chosen from, when it is not all that the counts hold
      Counted = Data.define(:facets, :terms, :names)

      # @return [Array<Suggestion>] those nearest to a third of the set first
      def to_a
        taken = Hash.new(0)
        candidates.sort_by { |one| one.count.then { [ (it.fdiv(@total) - BEST).abs, -it, one.text ] } }.select { (taken[it.of] += 1) <= OF_ONE }.first(MOST)
      end

      private

      def candidates
        [ *@counts.facets, *@counts.terms, *@counts.names ].flat_map do |group|
          group.values.reject(&:on).select { it.count.between?(FEWEST, @total * SHARE) }.map { Suggestion.new(**it.to_h.slice(:text, :count, :filter), of: group.label) }
        end
      end
    end
  end
end
