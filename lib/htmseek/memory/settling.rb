# frozen_string_literal: true

module Htmseek
  module Memory
    # Brings what is written on the memories of a collection in line with its
    # documents: whose each is, whether that has a date, and which sources list it.
    # For memories from before that was written down, and after an import that broke
    # off. It can be done again, and does nothing when all is in line.
    class Settling
      # @return [Hash{String => Integer}] name of a collection => how many memories were not in line
      def self.all = ::Collection.order(:id).all.to_h { [ it.name, new(it).call ] }.select { |_, count| count.positive? }

      # @param collection [::Collection]
      def initialize(collection) = @collection = collection

      # @return [Integer] how many memories were not in line
      def call
        wrong = @collection.within { behind }
        return 0 if wrong.empty?

        Store.new(@collection).change do
          Holding.new(wrong.map { it[:id] }).settle
          ::Document.where(id: wrong.filter_map { it[:document_id] }).order(:id).each { Annotation.new(it).call }
        end
        wrong.size
      end

      private

      # @return [Array<Hash>] id: of a memory, and document_id: whose it should be, nil for nobody
      def behind
        HTM.db.fetch(<<~SQL, @collection.namespace).all
          WITH held AS (
            SELECT DISTINCT ON (node_id) node_id, current.document_id, documents.date,
              (SELECT coalesce(jsonb_agg(source_id ORDER BY source_id), '[]') FROM htmseek_listings listing WHERE listing.document_id = documents.id AND gone_at IS NULL) AS source_ids
            FROM (#{Holding.current.sql}) current JOIN htmseek_documents documents ON documents.id = current.document_id
            ORDER BY node_id, current.document_id
          )
          SELECT nodes.id, held.document_id FROM nodes LEFT JOIN held ON held.node_id = nodes.id
          WHERE namespace = ? AND deleted_at IS NULL AND (
            metadata -> 'document_id' IS DISTINCT FROM to_jsonb(held.document_id)
            OR held.document_id IS NOT NULL AND (metadata -> 'source_ids' IS DISTINCT FROM held.source_ids OR (metadata -> 'dated' IS NULL) <> (held.date IS NULL)))
        SQL
      end
    end
  end
end
