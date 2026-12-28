# frozen_string_literal: true

module Htmseek
  module Knowledge
    # The built graph and the questions the view asks of it. Everything is kept
    # as plain arrays and hashes of ids, ready to turn into JSON in the route.
    class Graph
      # What a graph is made of. readings: Array<Reading>; relations: see
      # Relations.of; cooccurrence: Array<Cooccurrence::Edge>, strongest first
      Parts = Data.define(:corpus, :readings, :relations, :cooccurrence) do
        # @param dataset [Htmseek::Dataset]
        # @return [Parts]
        def self.of(dataset)
          corpus   = Corpus.new(dataset)
          readings = Readings.of(dataset)
          new(corpus:, readings:, relations: Relations.of(readings, dataset.domain.relations.cohort), cooccurrence: Cooccurrence.edges(corpus.article_ids, dataset.articles.size))
        end

        # @return [Array<Cooccurrence::Edge>] those that count as real ties
        def strong = cooccurrence.select { it.npmi >= STRONG_NPMI }
      end

      extend Forwardable

      def_delegators :@parts, :relations, :cooccurrence

      # @return [Array<Hash>] see Leads
      attr_reader :leads

      # @param dataset [Htmseek::Dataset]
      # @return [Graph]
      def self.build(dataset) = new(Parts.of(dataset))

      # @param parts [Parts]
      def initialize(parts)
        corpus  = parts.corpus
        network = Network.new(corpus.ids, parts.relations, parts.strong)
        @parts  = parts
        @rows   = Nodes.new(corpus, network)
        @leads  = Leads.new(corpus, network.adjacency, @rows).rows
      end

      # @return [Array<Integer>] ids of all entities
      def nodes = @parts.corpus.ids

      # @return [Array<Hash>] see Relations.predicates
      def predicates = Relations.predicates(relations, wording)

      # @return [Hash] see Relations.precision
      def precision = Relations.precision(relations, wording)

      # The nodes and edges the main graph draws, filtered by the view's controls.
      #
      # @param filter [Hash] predicate:, min_evidence:, untyped:, limit:, see Drawing::Filter
      # @return [Hash]
      def view(**filter) = drawing.view(@parts.strong, Drawing::Filter.new(**Drawing::DEFAULTS, **filter))

      # One entity's neighbourhood, grouped for the ego view.
      #
      # @param entity_id [Integer] one merged into another entity gives that one
      # @return [Hash, nil] nil when there is no such entity
      def ego(entity_id, cap: 60)
        id = @parts.corpus.dataset.entity(entity_id)&.id
        drawing.ego(id, cap) if nodes.include?(id)
      end

      # The evidence for one typed relation: the sentences, each with the two
      # mentions marked and its article.
      #
      # @return [Hash]
      def evidence(subject_id, predicate, object_id)
        dataset = @parts.corpus.dataset
        hits    = @parts.readings.select { it.relation == [ subject_id, predicate.to_sym, object_id ] }
        { subject: @rows.row(subject_id), object: @rows.row(object_id), predicate: predicate.to_s,
          negated: hits.any?(&:negated), articles: hits.map(&:article_id).uniq, sentences: hits.map { it.sentence(dataset) } }
      end

      # The evidence for one untyped pair: the shared articles.
      #
      # @return [Hash]
      def cooccurrence_evidence(one_id, other_id)
        ends = [ one_id, other_id ].minmax
        edge = cooccurrence.find { it.ends.minmax == ends } || Cooccurrence::Edge.new(a: one_id, b: other_id, npmi: 0, articles: [])
        one, other = @rows.rows(edge.ends)
        { a: one, b: other, npmi: edge.npmi, articles: edge.articles }
      end

      # A heatmap of the strongest entities of two types, see Matrix
      #
      # @param rows [String] an entity type
      # @param cols [String] an entity type
      # @param n [Integer] how many of each type to show
      # @return [Hash]
      def matrix(rows, cols, n: 14)
        found = Matrix.new(@parts.corpus, relations, n).between(rows, cols)
        { rows: @rows.rows(found[:rows]), cols: @rows.rows(found[:cols]), cells: found[:cells] }
      end

      private

      # @return [Htmseek::Relations] of the domain
      def wording = @parts.corpus.dataset.domain.relations

      def drawing = Drawing.new(@parts.corpus, relations, @rows)
    end
  end
end
