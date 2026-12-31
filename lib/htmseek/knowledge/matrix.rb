# frozen_string_literal: true

module Htmseek
  module Knowledge
    # A heatmap of the strongest entities of two types: value is the evidence
    # for a typed relation between the pair, else their shared-article count.
    class Matrix
      # @param corpus [Corpus]
      # @param relations [Array<Hash>] see Relations.of
      # @param size [Integer] how many of each type to show
      def initialize(corpus, relations, size)
        @corpus    = corpus
        @relations = by_ends(relations)
        @size      = size
      end

      # @param row_type [String] an entity type
      # @param col_type [String] an entity type
      # @return [Hash] rows:, cols: ids in their order; cells:
      def between(row_type, col_type)
        rows  = fillers(row_type, @corpus.of_type(col_type))
        cols  = fillers(col_type, rows) # those that meet the rows shown, so no column is empty
        rows  = rows.select { meets_any?(it, cols) }
        cells = rows.product(cols).filter_map { |row, col| cell(row, col) }
        rows, cols = Seriation.order(rows, cols, cells.to_h { [ it.values_at(:row, :col), it[:value] ] })
        { rows:, cols:, cells: }
      end

      # Entities of +type+ that share the most articles with +others+, so that
      # the heatmap fills instead of showing a few cells in a grid of blanks.
      #
      # @return [Array<Integer>]
      def fillers(type, others)
        shared = @corpus.of_type(type).to_h { [ it, shared_with(it, others) ] }.reject { |_id, count| count.zero? }
        shared.sort_by { |id, count| [ -count, id ] }.first(@size).map(&:first)
      end

      # @return [Hash, nil] nil when nothing joins the two
      def cell(row, col)
        return if row == col

        articles = @corpus.shared(row, col).sort
        ends     = [ row, col ].minmax
        typed    = @relations.key?(ends)
        return if articles.empty? && !typed

        evidence, predicate = @relations[ends]&.values_at(:evidence, :predicate)

        { row:, col:, value: [ articles.size, evidence.to_i ].max, articles:, predicate:, typed: }
      end

      private

      def meets_any?(id, others) = others.any? { @corpus.meet?(id, it) }

      # @return [Integer] articles shared with each of +others+, added up
      def shared_with(id, others) = others.sum { @corpus.shared(id, it).size }

      # @return [Hash{Array(Integer, Integer) => Hash}] the relation with most
      #   evidence between two entities in either direction, by their ids, lower first
      def by_ends(relations) = relations.reverse.to_h { [ Relations.ends(it).minmax, it ] }
    end
  end
end
