# frozen_string_literal: true

module Htmseek
  class Charts
    # A chart of bars for each facet and each level of terms that the column has,
    # with more of its values than the column shows
    class Bars
      ROWS = 12

      # @param counts [ResultSet::Counts]
      # @param rows [Integer] bars of one chart; chosen values are there beside them
      # @param widening [Array<String>] charts whose values are counted as if none of them was chosen
      def initialize(counts, rows: ROWS, widening: [])
        @counts   = counts
        @rows     = rows
        @widening = widening
      end

      # @return [Array<Hash>] those that have a value
      def to_a = [ *@counts.facets, *@counts.terms ].filter_map { chart(it) }

      # @param group [ResultSet::Counts::Group] as the column has it
      # @return [Hash, nil]
      def chart(group)
        all    = group.more ? @counts.all_of(group.of) : group
        of     = all.of
        # HTM does not give all of them in the order of their counts, nor those of one count in the same order every time
        values = all.values.reject { it.count.zero? }.sort_by { |value| [ -value.count, value.text ] }
        shown  = values.first(@rows) | values.select(&:on)
        return if shown.empty?

        { of:, label: group.label, under: group.about[:under], more: all.more || values.size > shown.size, values: shown.map { bar(it) }, **({ widens: true } if @widening.include?(of)) }
      end

      private

      def bar(value) = value.to_h.slice(:text, :count, :filter, :on)
    end
  end
end
