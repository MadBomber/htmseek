# frozen_string_literal: true

module Htmseek
  # The graph of a search, on its way out of the server: as a page of its own that needs
  # no server.
  module Export
    module_function

    # @param slug [String] of the collection
    def file_name(slug) = "#{slug}-graph.html"

    # @param graph [Hash] see Graph.build
    # @param among [#links, #left_out] what one document leads to, by the numbers of the documents (Link.among)
    # @return [Hash] the graph with the layer linked: the positions of the points, two a line, from first. A link
    #   to a document that is not drawn is left out, and two of one kind and another are one line. links_left_out:
    #   how many there are beyond those that were read, which the page says
    def linked(graph, among)
      at    = graph[:points].each_with_index.filter_map { |point, position| [ point[:id], position ] if point[:kind] == "article" }.to_h
      lines = among.links.map { at.values_at(it.from, it.to) }.select(&:all?).uniq
      { **graph, layers: { **graph[:layers], linked: lines.flatten }, links_left_out: among.left_out }
    end

    # Where the template wants the colours of the theme
    COLOURS = "__COLOURS__"

    # @param title [String] the collection's name
    # @param theme [Theme] it has no style sheet to ask for its colours
    # @return [String] one HTML file with the data and the script in it
    def page(graph, title:, database:, theme: Core::DARK, template: File.read(Graph::TEMPLATE))
      Graph.page({ **graph, title:, database: }, template.sub(COLOURS) { theme.css })
    end
  end
end
