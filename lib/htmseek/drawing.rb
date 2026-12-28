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
    MOST = 28 # of shared things in one picture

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
      within = ResultSet::Suggestions.new(@set.counts, (@limit / ResultSet::Suggestions::SHARE).floor).to_a
      within.any? ? within : @set.suggestions
    end

    private

    # @return [Hash] documents:, shared: and left_out:, the number of shared things that are not drawn
    def picture
      ids    = @set.ids
      pieces = pieces_of(ids)
      rows   = rows_of(pieces.keys)
      found  = ids.filter_map { rows[it] }
      drawn  = Shared.new(@set.query, @place, pieces.slice(*rows.keys)).to_a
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
  end
end
