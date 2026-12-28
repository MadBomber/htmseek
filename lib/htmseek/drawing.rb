# frozen_string_literal: true

require_relative "result_set"

module Htmseek
  # The documents of a result set as they are drawn: each of them, and what two or
  # more of them have, which joins them. Above the limit there is no picture, but
  # filters that would make the set small enough for one.
  #
  # It reads the documents of the set and their memories, and nothing else. A search finds a document only when one
  # of its memories has all the words and names all that is asked for, so names and terms are those of such memories. Links
  # that one document has to another are not drawn yet: they would go beside
  # shared: in #picture, as pairs of document ids.
  class Drawing
    MOST = 28 # of shared things in one picture

    MATCHED = 1_000 # HTM lists no more memories than this at once

    require_relative "drawing/finders"
    require_relative "drawing/shared"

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
      within = ResultSet::Suggestions.new(all_that_is_counted, (@limit / ResultSet::Suggestions::SHARE).floor).to_a
      within.any? ? within : @set.suggestions
    end

    # The counts beside the results list only the most frequent names. Those that leave few enough are further
    # down, among the ones HTM was asked for anyway
    #
    # @return [#facets, #terms, #names]
    def all_that_is_counted
      names = ResultSet::Counts::Names
      every = ResultSet::Counts::Listing.new(@set.query, limit: names::ASKED)
      shown = @set.counts
      Counted.new(facets: shown.facets, terms: shown.terms, names: @place.within { names.new(@set, @place, every).groups })
    end

    # What Suggestions chooses from
    Counted = Data.define(:facets, :terms, :names)

    private

    # @return [Hash] documents:, shared: and left_out:, the number of shared things that are not drawn
    def picture
      ids    = @set.ids
      pieces = pieces_of(ids)
      rows   = rows_of(pieces.keys)
      found  = ids.filter_map { rows[it] }
      drawn  = shared(pieces.slice(*rows.keys))
      { documents: found.map { document(it) }, shared: drawn.first(MOST), left_out: [ drawn.size - MOST, 0 ].max }
    end

    # @param pieces [Hash{Integer => Array<Integer>}] the memories of each document
    # @return [Array<Hash>] what is shared, the most shared first
    def shared(pieces)
      alone = matching_pieces(pieces.keys)
      Shared.new(@set.query, @place, pieces.transform_values { it & alone }).to_a
    end

    # One question, as long as the documents have no more than MATCHED memories that match
    #
    # @return [Array<Integer>] the memories of these documents that match by themselves
    def matching_pieces(documents)
      return [] if documents.empty?

      words, options = @set.matching
      options = { **options.except(:distinct), metadata: { **options[:metadata], Matching::DOCUMENT => documents } }
      said = remember { it.facets(words, ids: true, **options) }
      return said[:ids] if said[:total] <= MATCHED || documents.one?

      documents.each_slice(documents.size.ceildiv(2)).flat_map { matching_pieces(it) }
    end

    def remember(&)
      robot = @set.asked.model? ? ResultSet::Asking::SLOW : ResultSet::Asking::ROBOT
      Memory.with(robot, namespace: @place.collection.namespace, revision: @place.revision, &)
    end

    def document(row) = { id: row[:id], title: row[:title], date: row[:date]&.iso8601 }

    # @return [Hash{Integer => Hash}]
    def rows_of(ids) = HTM.db[:htmseek_documents].where(id: ids, collection_id: @place.collection.id, forgotten_at: nil).select(:id, :title, :date).as_hash(:id)

    # @return [Hash{Integer => Array<Integer>}] the memories of the current text of each, in order
    def pieces_of(ids)
      HTM.db[:htmseek_pieces].join(:htmseek_versions, { id: :version_id, current: true })
                             .where(document_id: ids).order(:document_id, :position).select_hash_groups(:document_id, :node_id)
    end
  end
end
