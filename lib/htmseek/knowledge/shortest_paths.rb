# frozen_string_literal: true

module Htmseek
  module Knowledge
    # The shortest paths from one node to all it can reach, and how much each
    # node carries of them: one pass of Brandes' betweenness (2001) on an
    # unweighted graph.
    class ShortestPaths
      # A node that was reached. distance: edges from the source; count: how many
      # shortest paths lead to it; before: the nodes they come through
      Step = Struct.new(:distance, :count, :before) do
        # Counts the paths that come through the node +from+
        def arrive(from, paths)
          self.count += paths
          before << from
        end
      end

      # @param adjacency [Hash{Object => Enumerable}]
      def initialize(source, adjacency)
        @adjacency = adjacency
        @steps     = { source => Step.new(0, 1, []) } # in the order they were reached, so by distance
        @waiting   = [ source ]
        walk
      end

      # @return [Hash{Object => Float}] what each node carries, the farthest node
      #   first: the share of the paths to all others that lead through it
      def dependencies
        carried = Hash.new(0.0)
        @steps.to_a.reverse.to_h do |node, step|
          own = carried[node]
          step.before.each { carried[it] += (@steps[it].count.to_f / step.count) * (1 + own) }
          [ node, own ]
        end
      end

      private

      # Breadth first, so that a node is reached by a shortest path
      def walk
        leave(@waiting.shift) until @waiting.empty?
      end

      # Goes from +node+ to each of its neighbours
      def leave(node)
        neighbours      = @adjacency[node]
        distance, count = @steps[node].to_a
        distance       += 1
        neighbours.each { reach(it, distance) }
        @steps.values_at(*neighbours).each { it.arrive(node, count) if it.distance == distance }
      end

      # Notes a node that is reached for the first time, to go on from there later
      def reach(node, distance)
        return if @steps.key?(node)

        @steps[node] = Step.new(distance, 0, [])
        @waiting << node
      end
    end
  end
end
