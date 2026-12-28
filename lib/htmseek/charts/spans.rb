# frozen_string_literal: true

module Htmseek
  class Charts
    # Cuts the years of a set into parts of the same length
    module Spans
      MOST = 8

      # @param years [Array<Integer>] those that have a document
      # @param most [Integer] parts at most
      # @return [Array<Array(Integer, Integer)>] first and last year of each, from the earliest year to the latest
      def self.of(years, most: MOST)
        first, last = years.minmax
        return [] unless first

        width = (last - first + 1).fdiv(most).ceil
        first.step(last, width).map { [ it, [ it + width - 1, last ].min ] }
      end
    end
  end
end
