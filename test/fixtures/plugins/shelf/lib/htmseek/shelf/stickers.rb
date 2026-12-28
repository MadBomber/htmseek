# frozen_string_literal: true

module Htmseek
  module Shelf
    # Puts a sticker on any book, where the extension of that name is installed
    class Stickers < Htmseek::Enricher
      def self.about = EnricherInfo.new(name: "stickers", title: "Stickers", description: "Whether a book has a sticker", needs_extension: "stickers")

      def call(stored_list) = stored_list.to_h { [ it.id, Enrichment.new(facets: { "sticker" => true }) ] }
    end
  end
end
