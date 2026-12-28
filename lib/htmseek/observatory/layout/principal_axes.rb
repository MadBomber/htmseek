# frozen_string_literal: true

module Htmseek
  class Observatory
    module Layout
      # The two main directions in which the embeddings differ (PCA), from the
      # products of the centred vectors: with fewer articles than dimensions this
      # is the smaller problem.
      #
      # The order of the operations is part of the result: see Layout.
      module PrincipalAxes
        VANISHED = 1e-12 # a vector shorter than this has no direction

        module_function

        # @param cosines [Array<Array<Float>>]
        # @return [Array<Array<Float>>] x and y of each
        def start(cosines)
          return [] if cosines.empty?

          centred = centre(cosines)
          first,  one = power(centred)
          second, two = power(centred, without: first)
          stretch(first, one).zip(stretch(second, two))
        end

        # @return [Array<Float>] a unit vector as long as its eigenvalue asks for
        def stretch(vector, value) = vector.map { it * Math.sqrt([ value, 0.0 ].max) }

        # @return [Array<Array<Float>>] products of the vectors once their mean is taken off
        def centre(products)
          size  = products.size
          means = products.map { it.sum / size }
          whole = means.sum / size
          products.zip(means).map { |row, mean| centre_row(row, mean, means, whole) }
        end

        def centre_row(row, mean, means, whole) = row.zip(means).map { |value, other| value - mean - other + whole }

        # Power iteration: multiplying again and again leaves the main direction
        #
        # @param without [Array<Float>, nil] a direction to stay square to
        # @return [Array(Array<Float>, Float)] the unit vector and its eigenvalue
        def power(matrix, without: nil, rounds: 200)
          vector = matrix.each_index.map { Math.sin((it * 12.9898) + 1) }
          value  = 0.0
          rounds.times do
            vector = square_to(without, multiply(matrix, vector))
            value  = Math.sqrt(Layout.dot(vector, vector))
            return [ Array.new(vector.size, 0.0), 0.0 ] if value < VANISHED

            vector = shorten(vector, value)
          end
          [ vector, value ]
        end

        def multiply(matrix, vector) = matrix.map { Layout.dot(it, vector) }
        def shorten(vector, length)  = vector.map { it / length }

        # @param direction [Array<Float>, nil]
        # @return [Array<Float>] the vector without what it has of the direction
        def square_to(direction, vector)
          return vector unless direction

          along = Layout.dot(vector, direction)
          vector.zip(direction).map { |own, other| own - (along * other) }
        end
      end
    end
  end
end
