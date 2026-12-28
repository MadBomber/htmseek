# frozen_string_literal: true

module Htmseek
  module Clusters
    # One round of the Louvain method (see Clusters): every member begins as a
    # group of its own, and moves to the neighbouring group that raises modularity
    # most, one at a time, until no move helps.
    class Settling
      # A move must raise the modularity by more than this
      LEAST_GAIN = 1e-9

      # What the members are tied to. degree: weight of all ties of each member;
      # beside: for each member, weight by other member; double: twice all weights
      Network = Data.define(:degree, :beside, :double) do
        # @param size [Integer] members
        # @param edges [Array<Array>] from, to and weight
        # @return [Network]
        def self.of(size, edges)
          degree = Array.new(size, 0.0)
          beside = Array.new(size) { Hash.new(0.0) }
          edges.each do |from, to, weight|
            degree[from] += weight
            degree[to]   += weight
            next if from == to

            beside[from][to] += weight
            beside[to][from] += weight
          end
          new(degree:, beside:, double: degree.sum)
        end
      end

      # @param network [Network]
      # @param resolution [Float] higher gives more and smaller groups
      def initialize(network, resolution)
        @network    = network
        @resolution = resolution
        @total      = network.degree.dup
        @group      = @total.each_index.to_a
      end

      # @return [Array<Integer>] the group of each member, once no move helps
      def call
        return @group if @network.double.zero?

        nil while pass
        @group
      end

      # Lets every member move once
      #
      # @return [Boolean] whether one did
      def pass = @group.each_index.count { move(it) }.positive?

      # Lets one member move
      #
      # @return [Boolean] whether it did
      def move(member)
        here   = @group[member]
        weight = @network.degree[member]
        @total[here] -= weight
        best = best_group(pull(member), weight, here)
        @total[best] += weight
        @group[member] = best
        best != here
      end

      private

      # @return [Hash{Integer => Float}] weight of the member's ties to each group
      def pull(member)
        @network.beside[member].each_with_object(Hash.new(0.0)) { |(other, weight), sums| sums[@group[other]] += weight }
      end

      def best_group(pull, weight, here)
        gain = ->(target) { pull.fetch(target, 0.0) - (@resolution * @total[target] * weight / @network.double) }
        best = pull.keys.max_by(&gain)
        best && gain.call(best) > gain.call(here) + LEAST_GAIN ? best : here
      end
    end
  end
end
