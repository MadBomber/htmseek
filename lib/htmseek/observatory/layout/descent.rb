# frozen_string_literal: true

module Htmseek
  class Observatory
    module Layout
      # Moves the points until each has its nearest ones in meaning beside it: the
      # second half of t-SNE, gradient descent with momentum.
      #
      # The order of the operations is part of the result: see Layout.
      module Descent
        ROUNDS = 600
        EARLY  = 120 # rounds in which attraction is exaggerated, to gather the groups
        GATHER = [ 6.0, 0.5 ].freeze # exaggeration, and share of a step that goes on, in those
        SETTLE = [ 1.0, 0.8 ].freeze # and in the others
        FEW    = 5   # fewer points than this stay where they start

        module_function

        # @param cosines [Array<Array<Float>>]
        # @param points [Array<Array<Float>>] where to start
        # @return [Array<Array<Float>>]
        def refine(cosines, points, rounds: ROUNDS)
          size = points.size
          return points if size < FEW

          pull  = Layout.attraction(cosines)
          axes  = shrink(points).transpose
          steps = axes.map { Array.new(size, 0.0) }
          rounds.times { |round| axes, steps = advance(pull, axes, steps, *(round < EARLY ? GATHER : SETTLE)) }
          axes.transpose
        end

        # One round
        #
        # @param axes [Array(Array<Float>, Array<Float>)] x and y of each point
        # @param steps [Array(Array<Float>, Array<Float>)] how each moved in the last round
        # @param exaggeration [Float] see Forces.on
        # @param keep [Float] share of the last step that goes on
        # @return [Array(Array, Array)] the axes and the steps after it
        def advance(pull, axes, steps, exaggeration, keep)
          steps = turn(steps, Layout.forces(pull, *axes, exaggeration), keep)
          [ move(axes, steps), steps ]
        end

        # @return [Array<Array<Float>>] the same picture, so small that nothing is in the way of anything
        def shrink(points)
          widest = points.map(&:first).minmax.map(&:abs).max
          scale  = 1e-2 / (widest.nonzero? || 1.0)
          points.map { |across, up| [ across * scale, up * scale ] }
        end

        # @param steps [Array(Array<Float>, Array<Float>)] how each point moved in the last round, along x and y
        # @param forces [Array(Array<Float>, Array<Float>)]
        # @param keep [Float] share of the last step that goes on
        # @return [Array(Array<Float>, Array<Float>)] how each moves now
        def turn(steps, forces, keep)
          pace = steps.first.size * 0.35
          both_axes(steps, forces) { |last, push| (last * keep) - (pace * push) }
        end

        # @return [Array(Array<Float>, Array<Float>)] where each point is after the step
        def move(axes, steps) = both_axes(axes, steps) { |at, by| at + by }

        # @yieldparam pair [Float] what two pairs of axes have for one point along one axis
        # @return [Array(Array<Float>, Array<Float>)]
        def both_axes(ones, others, &each) = ones.zip(others).map { |one, other| one.zip(other).map(&each) }
      end
    end
  end
end
