# frozen_string_literal: true

require_relative "../markdown"

module Htmseek
  class ResultSet
    # A document on the page of results
    #
    # passage - Array of [ text, found ]: what the words found, or how the document begins
    # marks   - Array of Mark: what is named in it and what it is filed under
    # pieces  - in how many it is kept; piece: which of them the passage is from, counted from 1, nil when there is one
    Hit  = Value.define(:id, :title, :address, :date, :year, :venue, :kind, passage: [], marks: [], pieces: 1, piece: nil)

    # A name or a term, and the filter that narrows by it
    class Mark < Value.define(:text, :of, :filter)
      # @param filter [Hash] of Query::Filter
      # @return [Mark, nil] nil for what an address cannot say
      def self.of(text, of, **filter) = Query::Filter.new(**filter).then { new(text:, of:, filter: it.to_s) if it.readable? }
    end

    # The documents of one page, with what is shown of each
    class Hits
      %w[passages marks].each { require_relative "hits/#{it}" }

      COLUMNS = %i[id title address date kind facets details].freeze

      # @param set [ResultSet]
      # @param place [Place]
      # @param asking [Asking]
      # @param ids [Array<Integer>] the documents; those of the query's page unless others are given
      # @param matching [Matching] what tells which piece is the best
      def initialize(set, place, asking, ids: set.page_ids, matching: set.asked)
        @set    = set
        @place  = place
        @asking = asking
        @ids    = ids
        @matching = matching
      end

      # @return [Array<Hit>] in the order of the ids
      def to_a
        return [] if @ids.empty?

        @place.within do
          marks = Marks.new(pieces, chosen: @set.query.filters).to_h
          rows.values_at(*@ids).compact.map { |row| hit(row, marks) }
        end
      end

      private

      def hit(row, marks)
        id, kind, date = row.values_at(:id, :kind, :date)
        facets  = described.facets(Described::Row.new(**row.slice(:kind, :title, :date, :facets, :details)))
        address = row[:address].to_s
        count   = pieces.fetch(id).size
        passage, piece = passages.of(id)
        passage = Passages.unsigned(passage) if Markdown.written?(kind)
        Hit.new(id:, title: row[:title], address: (address if address.match?(%r{\Ahttps?://})), date: date&.iso8601, year: date&.year,
                venue: described.venue(kind, facets), kind:, passage:, marks: marks.fetch(id, []), pieces: count, piece: (piece if count > 1))
      end

      def described = @described ||= Described.new

      def passages = @passages ||= Passages.new(@matching, @asking, pieces)

      # @return [Hash{Integer => Hash}]
      def rows
        HTM.db[:htmseek_documents].where(id: @ids, collection_id: @place.collection.id, forgotten_at: nil).select(*COLUMNS).as_hash(:id)
                                  .slice(*pieces.keys)
      end

      # @return [Hash{Integer => Array<Integer>}] the memories of the current text of each, in order
      def pieces
        @pieces ||= HTM.db[:htmseek_pieces].join(:htmseek_versions, { id: :version_id, current: true })
                                           .where(document_id: @ids).order(:document_id, :position).select_hash_groups(:document_id, :node_id)
      end
    end
  end
end
