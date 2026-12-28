# frozen_string_literal: true

module Htmseek
  class Drawing
    # What two or more of some documents have: names, terms and the values of facets.
    # Not what all of them have, unless they are few. It is called within the collection.
    class Shared
      ALL_BELOW = 4 # of fewer documents, what all of them have is drawn too

      # Something that documents share
      #
      # kind  - :name, :term or :facet
      # group - its type, vocabulary or facet; label: what that is called
      # token - its colour in the theme
      Thing = Data.define(:kind, :group, :label, :token, :text, :filter)

      # What is named in each document, and what it is filed under: all of it, not only the most telling
      class Named < ResultSet::Hits::Marks
        def to_h = marks
      end

      # @param query [Query] what it is narrowed by joins nothing
      # @param place [ResultSet::Place]
      # @param pieces [Hash{Integer => Array<Integer>}] the memories of each document that match the query
      def initialize(query, place, pieces)
        @query  = query
        @place  = place
        @pieces = pieces
      end

      # @return [Array<Hash>] the fields of a Thing and documents:, the most shared first
      def to_a
        total, chosen = @pieces.size, @query.filters.map(&:to_s)
        # What is chosen goes last: a term above it has to be given what is filed under it first
        left = Finders.new(@place, @pieces.keys).of(with_those_below(things))
          .reject { chosen.intersect?([ it[:filter], *it.delete(:also) ]) }
          .select { |one| one[:documents].size.then { it >= 2 && (it < total || total < ALL_BELOW) } }
        most_shared_first(left)
      end

      private

      def most_shared_first(things) = things.sort_by { [ -it[:documents].size, it[:text].downcase, it[:filter] ] }

      # @return [Array<Hash>] each thing once, with all documents that have it
      def things
        [ *names_and_terms, *facet_values ].group_by { |_id, thing| thing.filter }.values
                                           .map { |same| { **same.first.last.to_h, documents: same.map(&:first).uniq } }
      end

      # A term has what is filed below it too, as choosing it does
      def with_those_below(things)
        terms = things.select { it[:kind] == :term }
        things.map do |one|
          next one unless one[:kind] == :term

          below = terms.select { it[:filter].start_with?("#{one[:filter]}:") }
          { **one, documents: one[:documents] | below.flat_map { it[:documents] } }
        end
      end

      # @return [Array<Array(Integer, Thing)>] each document with each name and term that it has
      def names_and_terms
        Named.new(@pieces).to_h.flat_map { |id, marks| marks.map { [ id, thing(**it.to_h) ] } }
      end

      # Of a mark: its filter begins with what it is
      #
      # @return [Thing]
      def thing(text:, of:, filter:)
        kind = filter[/\A[a-z]+/].to_sym
        label, token = kind == :name ? name_group(of) : term_group(of)
        Thing.new(kind:, group: of, label:, token:, text:, filter:)
      end

      # @return [Array(String, String)] what a type of name is called, and its colour: that of its place in the domain
      def name_group(type)
        kind = @place.domain.kind(type)
        place = kind&.place
        [ kind&.plural || type.tr("_", " ").capitalize, (place ? "c#{place}" : "entity") ]
      end

      def term_group(vocabulary) = [ titles.fetch(vocabulary, "Terms"), "tag" ]

      def titles = @titles ||= @place.vocabularies.to_h { [ it.name, it.title ] }

      # What a memory says of the facets of its document: the same that HTM counts and narrows by
      #
      # @return [Array<Array(Integer, Thing)>]
      def facet_values
        said    = metadata_of(@pieces.values.filter_map(&:first))
        columns = drawn_columns
        @pieces.flat_map do |id, nodes|
          columns.flat_map { values_of(it, said.fetch(nodes.first, {})) }.map { [ id, it ] }
        end
      end

      # @return [Array<Matching::Column>] the facets that are offered beside the results, and every list, such as of people
      def drawn_columns = @place.columns + @place.facets.select { it.type == :list && !it.narrow }.map { Matching::Column.new(it) }

      # @param column [Matching::Column]
      # @param metadata [Hash] of a memory
      # @return [Array<Thing>]
      def values_of(column, metadata)
        key, label = column.facet.to_h.values_at(:key, :label)
        Array(metadata[column.name]).filter_map do |value|
          filter = Query::Filter.new(kind: :facet, key:, value: value.to_s)
          Thing.new(kind: :facet, group: key, label:, token: "proposition", text: said(column, value), filter: filter.to_s) if filter.readable?
        end
      end

      # @return [String] a value for people
      def said(column, value) = (column.source? ? @place.sources : ResultSet::Counts::Columns::SAID).fetch(value, value).to_s

      # @return [Hash{Integer => Hash}]
      def metadata_of(nodes)
        HTM.db[:nodes].where(id: nodes, namespace: HTM::Namespace.home).select_hash(:id, :metadata).transform_values(&:to_h)
      end
    end
  end
end
