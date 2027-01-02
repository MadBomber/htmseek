# frozen_string_literal: true

require "digest"
require "json"
require_relative "export/scripts"

module Htmseek
  # The graph of a search, on its way out of the server: as a page of its own that needs no server. It is the picture of
  # the Graph tab, drawn by the same scripts. How the reader has turned it only the reader's page knows, which writes
  # that in (public/js/graph/save.js)
  module Export
    TEMPLATE = File.join(__dir__, "export/page.html")
    STYLE    = File.join(Scripts::ROOT, "public/css/graph.css")
    LICENCES = File.join(Scripts::VENDOR, "LICENSES.txt")
    DRAWN    = %i[total exact documents shared left_out links links_left_out].freeze

    module_function

    # @param slug [String] of the collection
    def file_name(slug) = "#{slug}-graph.html"

    # @param drawing [Hash] see Drawing#to_h
    # @param points [Array<Hash>] the documents, see Graph.article_point
    # @param wording [String] what the collection calls its documents
    # @return [Hash] what the page draws, and what it says about a document that is clicked
    def data(drawing, points, title:, wording: "documents")
      details = points.select { it[:kind] == "article" }.to_h { [ it[:id], it.slice(:text, :url, :facts).compact ] }
      { title:, wording:, **drawing.slice(*DRAWN), details: }
    end

    # @param data [Hash] see .data
    # @param themes [Array<Theme>] those that the reader may have; the page knows by itself which
    # @return [String] one HTML file with the data, the scripts and the styles in it
    def page(data, themes: Core::THEMES, template: File.read(TEMPLATE), scripts: Scripts.new)
      parts = { "__COLOURS__" => Theme.css([ Core::LIGHT, *themes ].uniq), "__GRAPH_STYLE__" => File.read(STYLE), "__DRAWING__" => inside(JSON.generate(data)),
                "__LICENCES__" => File.read(LICENCES).gsub("<", "&lt;"), "__SCRIPTS__" => scripts.to_s, "__ENTRY__" => scripts.entry }
      template.gsub(Regexp.union(parts.keys), parts)
    end

    # @param json [String]
    # @return [String] the same without a "<", so that a title cannot end the script element
    def inside(json) = json.gsub("<", '\u003c')

    # @return [String] another one whenever a file that the page is made of is another
    def version(scripts = Scripts.new) = [ TEMPLATE, STYLE ].map { File.read(it) }.push(scripts.to_s).then { Digest::SHA256.hexdigest(it.join) }
  end
end
