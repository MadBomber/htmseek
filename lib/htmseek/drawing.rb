# frozen_string_literal: true

require_relative "result_set"

module Htmseek
  # The documents of a result set as they are drawn: each of them, and what two or
  # more of them have, which joins them. Of more than were chosen (Size) the first are drawn, in the
  # order of the results, and there are filters that would make the set small enough to draw all of it.
  #
  # It reads the documents of the set and their memories, and nothing else. A search finds a document only when one
  # of its memories has all the words and names all that is asked for, so names and terms are those of such memories. Links
  # that one document has to another are read from htmseek_links: those that begin and
  # end in the picture.
  class Drawing
    LINKS = 1_000 # between documents in one picture

    MATCHED = 1_000 # HTM lists no more memories than this at once

    require_relative "drawing/finders"
    require_relative "drawing/shared"
    require_relative "drawing/size"

    # @param set [ResultSet]
    # @param size [Size] how much of it is drawn
    # @param place [ResultSet::Place] what is known about the collection
    def initialize(set, size: Size.read, place: ResultSet::Place.new(set.collection, Htmseek.registry))
      @set   = set
      @size  = size
      @place = place
    end

    # @return [Hash]
    def to_h = @set.attempting { answer }

    # @return [Array<ResultSet::Suggestion>] filters that leave few enough for all of it to be drawn; when there are none, those that narrow well
    def narrower
      shown   = @set.counts
      counted = ResultSet::Suggestions::Counted.new(facets: @set.narrowing(shown.facets), terms: shown.terms, names: every_name)
      # Suggestions takes what has at most SHARE of the total it is given
      within = suggested(counted, @size.documents.fdiv(ResultSet::Suggestions::SHARE).ceil)
      total  = @set.total
      return within if within.any? || total <= @size.documents

      suggested(counted.with(names: shown.names), total)
    end

    private

    # @return [Hash]
    def answer
      drawn = @place.within { picture }
      { **ResultSet::Answer.about(@set), exact: @set.exact?, sort: @set.sort, limit: @size.documents, most: @size.most, shared_limit: @size.shared,
        choices: @size.choices(total: @set.total, shared: drawn[:shared].size + drawn[:left_out]),
        **drawn, suggestions: @set.at_most?(@size.documents) ? [] : narrower.map(&:to_h) }
    end

    def suggested(counted, total) = ResultSet::Suggestions.new(counted, total).to_a

    # The counts beside the results list only the most frequent names. Those that leave few enough are further
    # down, among the ones HTM was asked for anyway
    #
    # @return [Array<ResultSet::Counts::Group>]
    def every_name
      names = ResultSet::Counts::Names
      every = ResultSet::Counts::Listing.new(@set.query, limit: names::ASKED)
      @place.within { names.new(@set, @place, every).groups }
    end

    # @return [Hash] documents:, shared: and left_out:, the number of shared things that are not drawn; links: and
    #   links_left_out:, see #links
    def picture
      ids    = @set.ids.first(@size.documents)
      pieces = pieces_of(ids)
      rows   = rows_of(pieces.keys)
      found  = ids.filter_map { rows[it] }
      drawn  = shared(pieces.slice(*rows.keys))
      shown  = drawn.reject { it[:unasked] }.first(@size.shared)
      { documents: found.map { document(it) }, shared: shown, left_out: drawn.size - shown.size, **links(found.pluck(:id)) }
    end

    # What one document of the picture leads to, when that is in the picture too. A link and an embed of the same
    # document are two
    #
    # @param ids [Array<Integer>] the documents that are drawn
    # @return [Hash] links: [{ from:, to:, kind: }] by the numbers of documents; links_left_out: how many more there are
    def links(ids, most: LINKS)
      among = ::Link.among(ids, limit: most)
      { links: among.links.map(&:to_h), links_left_out: among.left_out }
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
