# frozen_string_literal: true

module Htmseek
  class Observatory
    module Layout
      # How much each pair of points belongs together: the same total for every
      # point, shared out over about PERPLEXITY neighbours (the first half of t-SNE).
      #
      # The order of the operations is part of the result: see Layout.
      module Attraction
        PERPLEXITY = 12    # about how many neighbours a point holds on to
        LEAST      = 1e-12 # so that no pair is without any
        TRIES      = 60
        CLOSE      = 1e-5  # entropy this near to what is wanted will do

        module_function

        # @param cosines [Array<Array<Float>>]
        # @return [Array<Array<Float>>]
        def of(cosines)
          size   = cosines.size
          target = Math.log([ PERPLEXITY, (size - 1) / 3.0 ].min)
          rows   = cosines.each_with_index.map { |row, own| shares(distances(row), own, target) }
          rows.zip(rows.transpose).map { |mine, theirs| both_ways(mine, theirs, 2 * size) }
        end

        # @return [Array<Float>] distances of unit vectors, squared
        def distances(cosines) = cosines.map { 2 * (1 - it) }

        def both_ways(mine, theirs, total) = mine.zip(theirs).map { |one, other| [ (one + other) / total, LEAST ].max }

        # @param distances [Array<Float>] from point +own+, squared
        # @param target [Float] entropy the shares must have
        # @return [Array<Float>] of each point in what +own+ has to give, 1 in all
        def shares(distances, own, target)
          low, high, sharpness = 0.0, nil, 1.0
          result = []
          TRIES.times do
            result = falling(distances, own, sharpness)
            excess = entropy(result) - target
            break if excess.abs < CLOSE

            low, high, sharpness = narrow(low, high, sharpness, excess)
          end
          result
        end

        # One step of the search for the sharpness that gives the wanted entropy
        #
        # @param excess [Float] entropy above the wanted one: positive when sharper is needed
        # @return [Array(Float, Float, Float)] the new bounds and what to try next
        def narrow(low, high, sharpness, excess)
          excess.positive? ? low = sharpness : high = sharpness
          [ low, high, high ? (low + high) / 2 : sharpness * 2 ]
        end

        # @return [Array<Float>] shares that fall with the distance, the faster the sharper
        def falling(distances, own, sharpness)
          nearest = distances.each_with_index.reject { |_distance, at| at == own }.map(&:first).min
          weights = distances.map { Math.exp((nearest - it) * sharpness) }
          weights[own] = 0.0
          total = weights.sum
          weights.map { it / total }
        end

        # @return [Float]
        def entropy(shares) = -shares.sum { it.positive? ? it * Math.log(it) : 0.0 }
      end
    end
  end
end
