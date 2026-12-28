# frozen_string_literal: true

require_relative "result_set"

module Htmseek
  # The documents of a result set as they are drawn: each of them, and what two or
  # more of them have, which joins them. Above the limit there is no picture, but
  # filters that would make the set small enough for one.
  #
  # It reads the documents of the set and their memories, and nothing else. Links
  # that one document has to another are not drawn yet: they would go beside
  # shared: in #picture, as pairs of document ids.
  class Drawing
    MOST      = 28 # of shared things in one picture
    ALL_BELOW = 4  # of fewer documents, what all of them have is drawn too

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

    # @param set [ResultSet]
    # @param limit [Integer] most documents that are drawn
    # @param place [ResultSet::Place] what is known about the collection
    def initialize(set, limit: Settings.get("core", "graph_limit"), place: ResultSet::Place.new(set.collection, Htmseek.registry))
      @set   = set
      @limit = limit
      @place = place
    end

    # @return [Hash]
    def to_h
      about = { **ResultSet::Answer.about(@set), exact: @set.exact?, limit: @limit }
      return { **about, too_many: true, suggestions: narrower.map(&:to_h) } unless @set.at_most?(@limit)

      { **about, too_many: false, **@place.within { picture } }
    end

    # @return [Array<ResultSet::Suggestion>] filters that leave few enough to be drawn; when there are none, those that narrow well
    def narrower
      # Suggestions takes what has at most SHARE of the total it is given
      within = ResultSet::Suggestions.new(@set.counts, (@limit / ResultSet::Suggestions::SHARE).floor).to_a
      within.any? ? within : @set.suggestions
    end

    private

    # @return [Hash] documents:, shared: and left_out:, the number of shared things that are not drawn
    def picture
      pieces = pieces_of(@set.ids)
      rows   = rows_of(pieces.keys)
      found  = @set.ids.filter_map { rows[it] }
      drawn  = shared(held(pieces.slice(*rows.keys)), found.size)
      { documents: found.map { document(it) }, shared: drawn.first(MOST), left_out: [ drawn.size - MOST, 0 ].max }
    end

    def document(row) = { id: row[:id], title: row[:title], date: row[:date]&.iso8601 }

    # @return [Hash{Integer => Hash}]
    def rows_of(ids) = HTM.db[:htmseek_documents].where(id: ids, collection_id: @place.collection.id, forgotten_at: nil).select(:id, :title, :date).as_hash(:id)

    # @return [Hash{Integer => Array<Integer>}] the memories of the current text of each, in order
    def pieces_of(ids)
      HTM.db[:htmseek_pieces].join(:htmseek_versions, { id: :version_id, current: true })
                             .where(document_id: ids).order(:document_id, :position).select_hash_groups(:document_id, :node_id)
    end

    # @param pieces [Hash{Integer => Array<Integer>}]
    # @return [Array<Array(Integer, Thing)>] each document with each thing that it has
    def held(pieces) = [ *names_and_terms(pieces), *facet_values(pieces) ]

    def names_and_terms(pieces)
      Named.new(pieces, chosen: @set.query.filters).to_h.flat_map { |id, marks| marks.map { [ id, thing(it) ] } }
    end

    # @param mark [ResultSet::Mark] its filter begins with what it is
    # @return [Thing]
    def thing(mark)
      kind = mark.filter[/\A[a-z]+/].to_sym
      label, token = kind == :name ? name_group(mark.of) : term_group(mark.of)
      Thing.new(kind:, group: mark.of, label:, token:, text: mark.text, filter: mark.filter)
    end

    # @return [Array(String, String)] what a type of name is called, and its colour: that of its place in the domain
    def name_group(type)
      kind = @place.domain.kind(type)
      [ kind&.plural || type.tr("_", " ").capitalize, (kind&.place ? "c#{kind.place}" : "entity") ]
    end

    def term_group(name) = [ @place.vocabularies.find { it.name == name }&.title || "Terms", "tag" ]

    # What a memory says of the facets of its document: the same that HTM counts and narrows by
    def facet_values(pieces)
      said    = metadata_of(pieces.values.map(&:first))
      columns = drawn_columns
      chosen  = @set.query.filters.map(&:to_s)
      pieces.flat_map do |id, nodes|
        columns.flat_map { values_of(it, said.fetch(nodes.first, {})) }.reject { chosen.include?(it.filter) }.map { [ id, it ] }
      end
    end

    # @return [Array<Matching::Column>] those that are offered beside the results, and every list, such as of people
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

    # @param held [Array<Array(Integer, Thing)>]
    # @param total [Integer] documents in the picture
    # @return [Array<Hash>] what two or more have, but not all of them unless they are few; the most shared first
    def shared(held, total)
      with_those_below(held.group_by { |_id, thing| thing.filter }.values.map { |same| { **same.first.last.to_h, documents: same.map(&:first).uniq } })
        .select { |one| one[:documents].size.then { it >= 2 && (it < total || total < ALL_BELOW) } }
        .sort_by { [ -it[:documents].size, it[:text].downcase, it[:filter] ] }
    end

    # A term has what is filed below it too, as choosing it does
    #
    # @param things [Array<Hash>]
    # @return [Array<Hash>]
    def with_those_below(things)
      terms = things.select { it[:kind] == :term }
      things.map do |one|
        next one unless one[:kind] == :term

        below = terms.select { it[:filter].start_with?("#{one[:filter]}:") }
        { **one, documents: one[:documents] | below.flat_map { it[:documents] } }
      end
    end
  end
end
