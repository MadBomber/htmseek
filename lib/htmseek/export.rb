# frozen_string_literal: true

module Atlas
  # The whole graph, on its way out of the server: as columns for the Graph
  # view, and as a page of its own that needs no server.
  module Export
    FILE_NAME = "pubmed_graph.html"

    module_function

    # Columns are half the size of one object a point, and what the view
    # computes with is typed arrays anyway. What the drawer shows (abstracts,
    # authors, links) is left out.
    #
    # @param graph [Hash] see PubmedGraph.build and PubmedClusters.build
    # @return [Hash] kinds: [[kind, how many]] in the order of the points;
    #   ids:, labels:, membership: one of each point; types: and aliases: one of
    #   each entity; dates: one of each article; layers:, weights:, clusters: as in +graph+
    def columns(graph)
      points             = graph[:points]
      articles, entities = %w[article entity].map { |kind| points.select { it[:kind] == kind } }
      {
        kinds: runs(column(points, :kind)), ids: column(points, :id), labels: column(points, :label),
        types: column(entities, :type), aliases: column(entities, :aliases), dates: column(articles, :date),
        **graph.slice(:membership, :layers, :weights, :clusters)
      }
    end

    def column(points, field) = points.map { it[field] }

    # @return [Array<Array>] each value with how often it follows itself:
    #   %w[a a b] gives [['a', 2], ['b', 1]]
    def runs(values) = values.chunk_while { |one, other| one == other }.map { [ it.first, it.size ] }

    # @return [String] one HTML file with the data and the script in it
    def page(graph, database:, template: File.read(PubmedGraph::TEMPLATE)) = PubmedGraph.page({ **graph, database: }, template)
  end
end
