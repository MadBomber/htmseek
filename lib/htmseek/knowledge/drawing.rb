# frozen_string_literal: true

module Htmseek
  module Knowledge
    # What the main graph and the ego view draw: typed relations, and quietly
    # behind them the pairs that are only mentioned together.
    class Drawing
      BACKDROP = 130 # untyped edges drawn at most, so they stay a backdrop and never a hairball

      # The controls of the main graph.
      #   predicate: only this typed predicate (and no untyped) when set
      #   min_evidence: fewest pieces of evidence an edge needs
      #   untyped: include the quiet "mentioned together" edges
      #   limit: most nodes to return, by importance
      Filter = Data.define(:predicate, :min_evidence, :untyped, :limit) do
        # @return [Boolean] whether a relation is to be drawn
        def draws?(relation) = relation[:evidence] >= min_evidence && [ nil, relation[:predicate] ].include?(predicate)

        # @param edges [Array<Cooccurrence::Edge>]
        # @return [Array<Hash>] the untyped edges to draw
        def quiet(edges)
          return [] if predicate || !untyped

          edges.select { it.articles.size >= min_evidence }.first(BACKDROP).map(&:row)
        end
      end
      DEFAULTS = { predicate: nil, min_evidence: 1, untyped: true, limit: 220 }.freeze

      # @param corpus [Corpus]
      # @param relations [Array<Hash>] see Relations.of
      # @param nodes [Nodes]
      def initialize(corpus, relations, nodes)
        @corpus    = corpus
        @relations = relations
        @nodes     = nodes
      end

      # The nodes and edges the main graph draws
      #
      # @param edges [Array<Cooccurrence::Edge>] the strong ones, strongest first
      # @param filter [Filter]
      # @return [Hash]
      def view(edges, filter)
        typed = @relations.select { filter.draws?(it) }
        quiet = filter.quiet(edges)
        keep  = important(ends(typed, :subject, :object) | ends(quiet, :a, :b), filter.limit)
        { nodes: @nodes.rows(keep), typed: inside(typed, keep, :subject, :object), untyped: inside(quiet, keep, :a, :b),
          truncated: @corpus.ids.size - keep.size }
      end

      # One entity's neighbourhood, grouped for the ego view.
      #
      # @param id [Integer] an entity that is there
      # @param cap [Integer] most untyped neighbours
      # @return [Hash]
      def ego(id, cap)
        typed  = @relations.select { Relations.ends(it).include?(id) }
        linked = ends(typed, :subject, :object)
        quiet  = raw_neighbours(id).first(cap).reject { |row| linked.include?(row[:b]) }
        ids    = [ id ] | linked | quiet.map { it[:b] }
        { center: @nodes.row(id), nodes: @nodes.rows(ids), typed:, untyped: quiet,
          empty_note: ("This entity is never named with another in the corpus." if ids.one?) }
      end

      # Every entity that shares at least one article with +id+ (raw co-mention),
      # strongest first, those named in the same sentence marked. This is the
      # fallback that keeps the ego view from ever being a lone point: every
      # entity named with any other shows its neighbourhood.
      #
      # @return [Array<Hash>]
      def raw_neighbours(id)
        found = @corpus.ids.filter_map { together(id, it) unless it == id }
        found.sort_by { [ it[:sentence] ? 0 : 1, -it[:evidence] ] }
      end

      private

      # @return [Hash, nil] nil when the two share no article
      def together(id, other)
        articles = @corpus.shared(id, other).sort
        { a: id, b: other, evidence: articles.size, articles:, sentence: @corpus.sentence_mates(id).include?(other) } if articles.any?
      end

      # @param names [Array(Symbol, Symbol)] what the two ends are called
      # @return [Array<Integer>] ids at the ends of all rows
      def ends(rows, *names) = rows.flat_map { it.values_at(*names) }.uniq

      # @return [Array<Hash>] the rows with both ends in +keep+
      def inside(rows, keep, *names) = rows.select { |row| row.values_at(*names).all? { keep.include?(it) } }

      # @return [Set<Integer>] the entities in most articles
      def important(ids, limit) = ids.sort_by { -@corpus.articles_of(it).size }.first(limit).to_set
    end
  end
end
