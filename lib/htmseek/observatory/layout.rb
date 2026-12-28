# frozen_string_literal: true

require_relative "layout/field"
require_relative "layout/principal_axes"
require_relative "layout/attraction"
require_relative "layout/forces"
require_relative "layout/descent"
require_relative "layout/chains"

module Htmseek
  class Observatory
    # Puts articles on a plane by what they say: those with close embeddings end
    # up close. It starts from the two directions in which the embeddings differ
    # most (PCA) and then moves the points until each has its nearest ones in
    # meaning beside it (t-SNE). Nothing is random, so the same articles give the
    # same map.
    #
    # The order in which numbers are added and multiplied must stay as it is. A
    # last bit that differs grows over the hundreds of rounds into another map.
    module Layout
      NEAR = 8 # neighbours that .faithful looks at

      module_function

      # @param memories [Hash{Integer => Array<Integer>}] those of each article
      # @return [Hash{Integer => Array<Float>}] embedding of each article that has one
      def vectors(db, memories)
        found = embeddings(db, memories.values.flatten.uniq)
        memories.transform_values { |ids| found.values_at(*ids).compact }.reject { |_, own| own.empty? }.transform_values { middle(it) }
      end

      # @return [Hash{Integer => Array<Float>}] embedding of each memory that has one
      def embeddings(db, ids)
        db[:nodes].where(id: ids).exclude(embedding: nil).select(:id, Sequel.cast(:embedding, :text).as(:embedding))
                  .to_h { [ it[:id], parse(it[:embedding]) ] }
      end

      # @param vectors [Array<Array<Float>>] of the pieces of a text
      # @return [Array<Float>] what lies between them
      def middle(vectors)
        return vectors.first if vectors.one?

        width = vectors.map(&:size).max
        vectors.map { it + Array.new(width - it.size, 0.0) }.transpose.map { mean(it) }
      end

      # @param text [String] a sparsevec: "{1:0.5,3:-0.25}/4", counted from 1
      # @return [Array<Float>]
      def parse(text)
        body, size = text.delete_prefix("{").split("}/")
        vector = Array.new(size.to_i, 0.0)
        body.split(",").map { it.split(":") }.each { |at, value| vector[at.to_i - 1] = value.to_f }
        vector.first(vector.rindex { !it.zero? }.to_i + 1)
      end

      # @param vectors [Hash{Integer => Array<Float>}]
      # @return [Field]
      def field(vectors)
        ids     = vectors.keys.sort
        cosines = cosines(vectors.values_at(*ids))
        points  = spread(refine(cosines, start(cosines)))
        Field.new(ids:, spots: ids.zip(points).to_h, cosines:, faithful: faithful(cosines, points))
      end

      # @return [Array<Array<Float>>] a row for each vector: its cosine with every one
      def cosines(vectors)
        width = vectors.map(&:size).max.to_i
        units = vectors.map { unit(it, width) }
        size  = units.size
        rows  = Array.new(size) { Array.new(size, 1.0) }
        units.each_index { mirror(rows, units, it) }
        rows
      end

      # @return [Array<Float>] the vector with length 1 and zeros up to +width+; all zeros when it has no length
      def unit(vector, width)
        length = Math.sqrt(vector.sum { it * it })
        return Array.new(width, 0.0) if length.zero?

        vector.map { it / length } + Array.new(width - vector.size, 0.0)
      end

      # Fills in the cosines of vector +own+ and those before it, on both sides of the diagonal
      def mirror(rows, units, own)
        row, vector = rows[own], units[own]
        own.times { rows[it][own] = row[it] = dot(vector, units[it]) }
      end

      def dot(one, other)
        sum = 0.0
        at  = 0
        while at < one.size
          sum += one[at] * other[at]
          at  += 1
        end
        sum
      end

      # @return [Float]
      def mean(numbers) = numbers.sum / numbers.size

      # @return [Array<Array<Float>>] x and y of each, see PrincipalAxes
      def start(cosines) = PrincipalAxes.start(cosines)

      # @return [Array(Array<Float>, Float)] see PrincipalAxes.power
      def power(matrix, **) = PrincipalAxes.power(matrix, **)

      # @return [Array<Array<Float>>] see Descent.refine
      def refine(cosines, points, **) = Descent.refine(cosines, points, **)

      # @return [Array<Array<Float>>] see Attraction.of
      def attraction(cosines) = Attraction.of(cosines)

      # @return [Array(Array<Float>, Array<Float>)] see Forces.on
      def forces(pull, xs, ys, exaggeration) = Forces.on(pull, xs, ys, exaggeration)

      # @return [Array<Array<Float>>] the same picture between 0 and 1, the longer side across
      def spread(points)
        return points.map { [ 0.5, 0.5 ] } if points.size < 2

        axes = points.transpose
        axes.reverse! if length(axes.last) > length(axes.first)
        axes.map { fill(it) }.transpose
      end

      def length(axis) = axis.max - axis.min

      # @return [Array<Float>] the numbers from 0 to 1; all 0.5 when they are the same
      def fill(axis)
        low, high = axis.minmax
        axis.map { high > low ? ((it - low) / (high - low)).round(4) : 0.5 }
      end

      # @return [Float] share of each article's closest NEAR in meaning that are
      #   also among its closest NEAR on the map
      def faithful(cosines, points, near: NEAR)
        size = points.size
        near = [ near, size - 1 ].min
        return 1.0 if near < 1

        kept = cosines.zip(points).each_with_index.sum do |(row, point), own|
          others = (0...size).to_a - [ own ]
          (others.max_by(near) { row[it] } & others.min_by(near) { apart(point, points[it]) }).size
        end
        kept.fdiv(size * near)
      end

      # @return [Float] distance of two points, squared
      def apart(one, other) = one.zip(other).map { |from, to| (from - to)**2 }.reduce(:+)

      # Puts alike items side by side
      #
      # @yieldparam pair [Object] two items; the block says how alike they are
      # @return [Array]
      def seriate(items, &) = Chains.seriate(items, &)
    end
  end
end
