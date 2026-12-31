# frozen_string_literal: true

module Htmseek
  module Shelf
    # The same books, as a source that says little about itself has them: a
    # listing names the newest only, a book is one in the whole collection, and
    # the core decides what happens when it changes
    class Catalogue < Source
      def self.about
        SourceInfo.new(kind: "catalogue", title: "Catalogue", description: "Cards of books in memory", noun: "catalogues",
                       where_label: "Name of the catalogue", limit_setting: "limit", corpus: "Catalogue", text: "card")
      end

      def list = super.with(complete: false)
    end
  end
end
