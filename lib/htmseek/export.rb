# frozen_string_literal: true

module Htmseek
  # The whole graph, on its way out of the server: as a page of its own that needs
  # no server.
  module Export
    module_function

    # @param slug [String] of the collection
    def file_name(slug) = "#{slug}-graph.html"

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
