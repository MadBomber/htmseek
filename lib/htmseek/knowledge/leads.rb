# frozen_string_literal: true

module Htmseek
  module Knowledge
    # Swanson ABC leads over the RAW co-mention graph. Two entities are a
    # candidate only when they never share an article (see Corpus). The
    # intermediates B come from the strong graph (typed + strong untyped), skip
    # hubs, skip a name that is part of an endpoint's name, and must tie the two
    # sides through different articles: A and B named together in one article, B
    # and C in another. A lead with no such split is dropped.
    class Leads
      HUB_ARTICLES = 8 # an entity in more of them bridges everything and so tells us nothing
      SHOWN        = 60

      # An intermediate and the articles it shares with each side
      Bridge = Data.define(:middle, :ab, :bc) do
        # Are the two sides backed by different articles? A lead whose arms both
        # rest on one article is worthless.
        def sound? = ab.any? && bc.any? && (ab | bc).size > 1

        # @param nodes [Nodes]
        # @return [Hash]
        def row(nodes) = { entity: nodes.row(middle), ab:, bc: }
      end

      # @param corpus [Corpus]
      # @param adjacency [Hash{Integer => Array<Integer>}] see Network#adjacency
      # @param nodes [Nodes]
      def initialize(corpus, adjacency, nodes)
        @corpus    = corpus
        @adjacency = adjacency
        @nodes     = nodes
      end

      # @return [Array<Hash>] a:, c:, strength:, via:, most telling first
      def rows(limit: SHOWN)
        scored = candidates.map { |ends, bridges| [ ends, bridges, strength(bridges) ] }
        scored.sort_by { |_ends, bridges, strength| [ -strength, -bridges.size ] }.first(limit).map { row(*it) }
      end

      # @return [Hash{Array(Integer, Integer) => Array<Bridge>}] the bridges of each pair
      def candidates
        found = middles.flat_map { |middle| bridges_over(middle) }
        found.group_by(&:first).transform_values { it.map(&:last) }
      end

      # @return [Array<Integer>] usable intermediates: named with something, and not a hub
      def middles = @corpus.ids.select { @corpus.articles_of(it).size.between?(1, HUB_ARTICLES) }

      # @return [Array<Array>] pairs that +middle+ joins, lower id first, each with its bridge
      def bridges_over(middle)
        partners = @adjacency[middle].select { @corpus.articles_of(it).any? }
        partners.combination(2).map(&:minmax).filter_map do |ends|
          found = bridge(ends, middle) if apart?(ends)
          [ ends, found ] if found
        end
      end

      # @param ends [Array(Integer, Integer)] two entities
      # @return [Boolean] whether it would say something new that they belong together
      def apart?(ends)
        return false if @corpus.meet?(*ends) || one_name?(ends)

        !ends.map { topics_of(it) }.reduce(:intersect?) # one topic's own vocabulary connects nothing new
      end

      # The evidence for A - B - C: ab is from the first of the ends, bc from the second
      #
      # @return [Bridge, nil] nil when it carries nothing
      def bridge(ends, middle)
        ab, bc = ends.map { @corpus.shared(it, middle).sort }
        Bridge.new(middle:, ab:, bc:).then { it if it.sound? }
      end

      # Is one endpoint's name contained in the other's (a synonym or a grain of
      # the same thing, not two things to connect)?
      def one_name?(ends)
        short, long = ends.map { @corpus.entity(it).name.to_s.downcase }.sort_by(&:length)
        short.length >= 4 && long.include?(short)
      end

      # @return [Set<Integer>] the topics of an entity's articles
      def topics_of(id) = @corpus.articles_of(id).filter_map { topic_of_articles[it] }.to_set

      # How many intermediates bridge a lead, each weighted down by how common
      # it is (a rarer B is a sharper lead)
      #
      # @return [Float]
      def strength(bridges) = bridges.sum { 1.0 / Math.log(2 + commonness(it)) }

      private

      def row(ends, bridges, strength)
        one, other = @nodes.rows(ends)
        { a: one, c: other, strength: strength.round(3), via: bridges.sort_by { commonness(it) }.map { it.row(@nodes) } }
      end

      # @return [Integer] articles of the intermediate
      def commonness(bridge) = @corpus.articles_of(bridge.middle).size

      # @return [Hash{Integer => Integer}]
      def topic_of_articles
        @topic_of_articles ||= @corpus.dataset.topics.flat_map { it.article_ids.product([ it.id ]) }.to_h
      end
    end
  end
end
