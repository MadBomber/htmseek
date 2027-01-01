# frozen_string_literal: true

module Htmseek
  class Reader
    # A tag's place in the tree that the names of the tags make, as the drawer shows it
    class Tree
      MOST = 100 # tags below one, and beside it, that are listed

      # @param around [Hash{Symbol => Array<Hash>}] see Lookup.around
      # @param facts [#terms] see Reader::Facts
      # @param written [#call] paths => Hash of what is written at the levels of those that came with the documents
      def initialize(around, facts, written: ->(_paths) { {} })
        @around  = around
        @facts   = facts
        @written = written
      end

      # @param tag [Dataset::Tag]
      # @return [Hash] path: each level from the top, children:, siblings:, term: what its vocabulary says of the tag;
      #   children_total: and siblings_total: where there are more than are listed
      def place(tag)
        name, vocabulary = tag.to_h.values_at(:name, :vocabulary)
        paths = TagPath.levels(name)
        terms = vocabulary ? @facts.terms(paths, vocabulary) : {}
        {
          path: @around[:path].map { level(it, terms) }, **listed(children: name, siblings: paths[-2]),
          term: terms[name]&.slice(:code, :synonyms, :elsewhere).presence
        }
      end

      private

      # @param places [Hash{Symbol => String, nil}] what a list is called => the place in the tree it is of
      # @return [Hash] each list, and how many there are of one that is longer
      def listed(places)
        names = @written.call(@around.values_at(*places.keys).flatten.pluck(:name))
        places.flat_map do |list, place|
          rows  = @around[list]
          total = rows.first&.fetch(:total).to_i
          [ [ list, rows.map { brief(it, place, names) } ], *([ [ :"#{list}_total", total ] ] if total > rows.size) ]
        end.to_h
      end

      # @param row [Hash] id:, name: and articles: of a tag
      # @param place [String] the place in the tree it is listed for
      # @param names [Hash{String => Array<String>}] what is written at the levels of the tags that have it
      # @return [Hash] what a list says of it
      def brief(row, place, names)
        tag = Dataset::Tag.new(**row.slice(:id, :name), vocabulary: nil, article_ids: [])
        { **Briefs.listed(tag, place, names), articles: row[:articles] }
      end

      def level(row, terms)
        path = row[:name]
        { label: terms.dig(path, :label) || TagPath.label(path), **row.slice(:id, :articles) }
      end
    end
  end
end
