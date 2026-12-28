# frozen_string_literal: true

module Htmseek
  # A source whose documents are a Hash that a test changes:
  #
  #   Htmseek::Shelf.items["ferns"] = { title: "Ferns", text: "Ferns like shade.", room: "hall", year: 1998, keywords: %w[shade] }
  #   Htmseek::Shelf.items("attic")["ferns"] = { ... }   a second shelf, for where: "attic"
  #   Htmseek::Shelf.items.delete("ferns")
  #   Htmseek::Shelf.complete = false                    the listings do not name everything
  #   Htmseek::Shelf.down!                               nothing can be reached, until up!
  #   Htmseek::Shelf.dry << "ferns"                      the enricher says :later to it
  #   Htmseek::Shelf.reset!                              empty again: call it in setup
  #
  # An item may also have address:, date:, people:, links:, terms: and details:.
  module Shelf
    MAIN = "main"

    class << self
      attr_accessor :complete
      attr_reader :dry

      def items(shelf = MAIN) = @shelves[shelf]

      def down! = @down = true

      def up! = @down = false

      # @raise [Unavailable] while it is down
      def reach! = (raise Unavailable, "The shelf cannot be reached" if @down)

      def reset!
        @shelves  = Hash.new { |shelves, name| shelves[name] = {} }
        @dry      = []
        @complete = true
        @down     = false
      end
    end
    reset!

    FACETS = [
      Facet.new(key: "room", label: "Room", type: :text, narrow: true),
      Facet.new(key: "year", label: "Year", type: :number),
      Facet.new(key: "keywords", label: "Keywords", type: :list, narrow: true),
      Facet.new(key: "authors", label: "Authors", type: :list, read: ->(document) { document.people.map(&:name) }),
      Facet.new(key: "isbn", label: "ISBN", type: :text, address: "https://books.example/isbn/%s"),
      Facet.new(key: "sticker", label: "Has a sticker", type: :boolean)
    ].freeze

    VIEWS = [ View.new(id: "shelf.place", slot: :drawer, title: "On the shelf", script: "/plugins/shelf/place.js", kinds: %w[shelf]) ].freeze
  end
end

require_relative "shelf/source"
require_relative "shelf/catalogue"
require_relative "shelf/watering"
require_relative "shelf/stickers"
