# frozen_string_literal: true

module Htmseek
  module Knowledge
    # Order rows and columns so filled cells gather into blocks: put each row
    # next to its heaviest column and each column next to its heaviest row
    # (a cheap one-pass seriation, enough to read the structure).
    module Seriation
      module_function

      # @param weight [Hash{Array(Object, Object) => Integer}] of a row and a column
      # @return [Array(Array, Array)] rows and columns in their order
      def order(rows, cols, weight)
        rows = beside_heaviest(rows, cols, weight)
        [ rows, beside_heaviest(cols, rows, weight.transform_keys(&:reverse)) ]
      end

      # @param weight [Hash{Array(Object, Object) => Integer}] of one of +ids+ and one of +others+
      # @return [Array] the ids in the order of the heaviest of the others for each
      def beside_heaviest(ids, others, weight) = ids.sort_by { heaviest(it, others, weight) }

      # @return [Integer] position of the first of the heaviest, 0 when there is none
      def heaviest(id, others, weight)
        weights = others.map { weight.fetch([ id, it ], 0) }
        weights.index(weights.max) || 0
      end
    end
  end
end
