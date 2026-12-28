# frozen_string_literal: true

require_relative "shortest_paths"

module Htmseek
  module Knowledge
    # What makes the graph interesting, read from an undirected adjacency of
    # entity ids: communities (label propagation), bridges (betweenness, Brandes)
    # and gaps (Swanson's ABC: two entities that share several neighbours but
    # never appear together — a lead, not a finding). All of it is pure graph
    # arithmetic, tested without a database.
    #
    # The adjacency is Hash{id => Set/Array of neighbour ids}; weights are not
    # used, so caller should pass the edges it wants counted (typed + strong
    # untyped) already filtered.
    module Analysis
      # Two entities that never meet. a, c: entity ids; shared: common neighbour ids
      Gap = Data.define(:a, :c, :shared) do
        def size = shared.size
      end

      module_function

      # @param nodes [Array<Object>] each has a place, also without an edge
      # @param edges [Array<Array(Object, Object)>]
      # @return [Hash{Object => Array}] distinct neighbours of each node
      def adjacency(nodes, edges)
        found = Hash.new { |hash, key| hash[key] = [] }
        nodes.each { found[it] }
        edges.each do |one, other|
          found[one] << other
          found[other] << one
        end
        found.transform_values(&:uniq)
      end

      # Communities by label propagation (Raghavan 2007), made repeatable by
      # visiting nodes in id order and breaking ties by smallest label.
      #
      # @param adjacency [Hash{Object => Enumerable}]
      # @param rounds [Integer] passes before giving up on a stable labelling
      # @return [Hash{Object => Integer}] node => community label (a member id)
      def communities(adjacency, rounds: 20)
        label   = adjacency.keys.to_h { [ it, it ] }
        ordered = adjacency.sort_by(&:first)
        rounds.times { break unless relabel(ordered, label) }
        label
      end

      # One pass of label propagation, changing +label+ as it goes
      #
      # @param ordered [Array<Array(Object, Enumerable)>] each node and its neighbours
      # @return [Boolean] whether a node got another label
      def relabel(ordered, label)
        before = label.dup
        ordered.each { |node, neighbours| label[node] = dominant_label(neighbours, label, label[node]) }
        label != before
      end

      # @return [Object] the label most of +neighbours+ carry; +current+ on a tie or when alone
      def dominant_label(neighbours, label, current)
        tally = neighbours.map { label[it] }.tally
        return current if tally.empty?

        top = tally.values.max
        tally.select { |_label, count| count == top }.keys.min
      end

      # Betweenness centrality (Brandes 2001) on the unweighted graph: how often
      # a node lies on shortest paths between others. High means a bridge.
      #
      # @param adjacency [Hash{Object => Enumerable}]
      # @return [Hash{Object => Float}] node => score (undirected, so halved)
      def betweenness(adjacency)
        nodes = adjacency.keys
        score = nodes.to_h { [ it, 0.0 ] }
        nodes.each { |source| accumulate(source, adjacency, score) }
        score.transform_values { it / 2.0 }
      end

      # One Brandes single-source pass, adding its dependencies into +score+.
      def accumulate(source, adjacency, score)
        ShortestPaths.new(source, adjacency).dependencies.each { |node, share| score[node] += share unless node == source }
      end

      # Swanson's ABC gaps: entities A and C that never share an article yet
      # share at least +min_shared+ neighbours B. Each is a hypothesis to check,
      # with the intermediates that suggest it.
      #
      # @param adjacency [Hash{Object => Enumerable}] the "mentioned together" graph
      # @param min_shared [Integer] fewest common neighbours a lead needs
      # @param limit [Integer] most leads to return
      # @return [Array<Gap>] most shared neighbours first
      def gaps(adjacency, min_shared: 3, limit: 120)
        neighbours = adjacency.transform_values(&:to_set)
        found = adjacency.keys.sort.combination(2).filter_map { |ends| gap(ends, *neighbours.values_at(*ends)) }
        found.select { |gap| gap.size >= min_shared }.sort_by { -it.size }.first(limit)
      end

      # @param ends [Array(Object, Object)] two nodes, and then the neighbours of each
      # @return [Gap, nil] nil when they already appear together
      def gap(ends, near_one, near_other)
        one, other = ends
        Gap.new(a: one, c: other, shared: ((near_one & near_other) - ends).sort) unless near_one.include?(other)
      end
    end
  end
end
