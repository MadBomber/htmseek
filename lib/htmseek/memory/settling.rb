# frozen_string_literal: true

module Htmseek
  module Memory
    # Brings what the core writes on the memories of a collection in line with its
    # documents: whose each is, as which piece, of which kind, whether that has a date,
    # which, and which sources list it. For memories from before that was written down. It can
    # be done again, and does nothing when all is in line.
    #
    # The facets and terms of a document are not compared: they are written in one change
    # with the document, and are written anew only where a memory goes to another one.
    #
    # HTM's lock is let go after some memories each, for others wait for it. When it breaks
    # off, the next time does the rest.
    class Settling
      FEW  = 50  # memories in one change, where each is looked at
      MANY = 200 # where one statement does them all: 10 ms each, as HTM has large indexes on them

      # @param collection [::Collection]
      # @param few [Integer]
      # @param many [Integer]
      def initialize(collection, few: FEW, many: MANY)
        @collection = collection
        @few        = few
        @many       = many
        @store      = Store.new(collection)
      end

      # @return [Integer] how many memories were not in line
      def call
        wrong = @collection.within { behind }
        own, others = wrong.partition { it[:own] }
        in_turn(others, @few) { give(it) }
        in_turn(own, @many) { correct(it) }
        wrong.size
      end

      private

      # @param rows [Array<Hash>] of behind
      # @param most [Integer] in one change
      # @yieldparam node_ids [Array<Integer>]
      def in_turn(rows, most)
        rows.map { it[:id] }.each_slice(most) { |node_ids| @store.change { yield node_ids } }
      end

      # To the documents they belong to, with the terms of those
      def give(node_ids)
        Holding.new(node_ids).settle
        ::Document.where(id: Holding.current.where(node_id: node_ids).select(:document_id)).order(:id).each { Annotation.new(it).call }
      end

      # What a memory says of its own document
      def correct(node_ids)
        HTM.db.fetch(<<~SQL, @collection.namespace).all
          WITH held AS (#{held(Holding.current.where(node_id: node_ids))})
          UPDATE nodes SET metadata = (metadata - 'dated') || held.core, occurred_at = coalesce(held.time, occurred_at),
            occurred_until = CASE WHEN held.time IS NULL THEN occurred_until END
          FROM held
          WHERE nodes.id = held.node_id AND namespace = ? AND deleted_at IS NULL AND metadata -> 'document_id' = held.core -> 'document_id'
          RETURNING nodes.id
        SQL
      end

      # @return [Array<Hash>] id: of a memory, and own: whether it says the right document
      def behind
        documents = ::Document.where(collection_id: @collection.id).select(:id)
        HTM.db.fetch(<<~SQL, @collection.namespace).all
          WITH held AS (#{held(Holding.current.where(document_id: documents))})
          SELECT nodes.id, metadata -> 'document_id' IS NOT DISTINCT FROM held.core -> 'document_id' AS own FROM nodes LEFT JOIN held ON held.node_id = nodes.id
          WHERE namespace = ? AND deleted_at IS NULL AND CASE WHEN held.node_id IS NULL THEN metadata -> 'document_id' IS NOT NULL ELSE
            (metadata - 'dated') || held.core <> metadata OR held.time IS NOT NULL AND (occurred_at IS DISTINCT FROM held.time OR occurred_until IS NOT NULL) END
          ORDER BY held.document_id, nodes.id
        SQL
      end

      # @param current [Sequel::Dataset] of Holding
      # @return [String] SQL: the dates of the documents, and the time of each
      def days
        dates = ::Document.where(collection_id: @collection.id).exclude(date: nil).distinct.select_map(:date)
        { date: dates, timestamptz: dates.map { Draft.time_of(it) } }.map { |type, values| HTM.db.literal(Sequel.pg_array(values, type)) }.join(", ")
      end

      # @return [String] SQL: node_id, document_id, core, which is what the core writes on it, see Draft#metadata, and
      #   time, when that has a date. Ruby makes the time of a date, as it does when a document is stored.
      def held(current)
        <<~SQL
          SELECT DISTINCT ON (node_id) node_id, document_id, jsonb_build_object('document_id', document_id, 'piece', position, 'kind', kind, 'source_ids',
            (SELECT coalesce(jsonb_agg(source_id ORDER BY source_id), '[]') FROM htmseek_listings listing WHERE listing.document_id = documents.id AND gone_at IS NULL)
            ) || CASE WHEN documents.date IS NULL THEN '{}' ELSE '{"dated": true}' END::jsonb AS core, days.time
          FROM (#{current.sql}) current JOIN htmseek_documents documents ON documents.id = document_id
          LEFT JOIN unnest(#{days}) AS days (date, time) ON days.date = documents.date ORDER BY node_id, document_id, position
        SQL
      end
    end
  end
end
