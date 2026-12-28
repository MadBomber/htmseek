# frozen_string_literal: true

module Htmseek
  class Observatory
    module Layout
      # What moves the points of the map in one round (the gradient of t-SNE).
      # Far fewer than a thousand points, so every pair is looked at, once: a
      # point has a row of what is between it and each point before it.
      #
      # The order of the operations is part of the result: see Layout.
      module Forces
        module_function

        # @param pull [Array<Array<Float>>] see Attraction.of
        # @param xs [Array<Float>]
        # @param ys [Array<Float>]
        # @param exaggeration [Float] how many times the attraction is counted
        # @return [Array(Array<Float>, Array<Float>)] force on each point along x and y
        def on(pull, xs, ys, exaggeration)
          close     = xs.each_index.map { closeness(xs, ys, it) }
          total     = in_order(close) * 2
          strengths = close.zip(pull).map { |row, ties| strengths(row, ties, total, exaggeration) }
          [ xs, ys ].map { along(it, strengths) }
        end

        # @return [Array<Float>] of point +own+ to each before it: 1 on the same spot, less the farther
        def closeness(xs, ys, own)
          x_here, y_here = xs[own], ys[own]
          row   = []
          other = 0
          while other < own
            across, up = x_here - xs[other], y_here - ys[other]
            row << (1.0 / (1.0 + (across * across) + (up * up)))
            other += 1
          end
          row
        end

        # Adds one after the other. Array#sum would round less, and lead to another map
        #
        # @return [Float]
        def in_order(rows)
          total = 0.0
          rows.flatten(1).each { total += it }
          total
        end

        # @param ties [Array<Float>] attraction of a point to all others
        # @return [Array<Float>] how hard a point is drawn to each before it; below 0 it is pushed
        def strengths(row, ties, total, exaggeration)
          found = []
          row.each { |near| found << (4 * ((exaggeration * ties[found.size]) - (near / total)) * near) }
          found
        end

        # @param axis [Array<Float>] x or y of each point
        # @return [Array<Float>] force on each point along the axis
        def along(axis, strengths)
          forces = Array.new(axis.size, 0.0)
          strengths.each_with_index { |row, own| draw(axis, row, own, forces) }
          forces
        end

        # Adds to +forces+ what is between point +own+ and those before it: as
        # much on the one as on the other, the other way
        def draw(axis, row, own, forces)
          here  = axis[own]
          other = 0
          while other < own
            force = row[other] * (here - axis[other])
            forces[own]   += force
            forces[other] -= force
            other += 1
          end
        end
      end
    end
  end
end
