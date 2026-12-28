# frozen_string_literal: true

module Htmseek
  class Reader
    # How many documents of a source no search finds, and why. The page of a source counts
    # them too, so without this a search for the source seems to have lost some.
    class Unfound
      # Of its documents that are not forgotten
      SQL = <<~SQL
        SELECT count(*) AS listed, count(*) FILTER (WHERE NOT held AND failed) AS failed, count(*) FILTER (WHERE NOT held AND NOT failed) AS waiting,
               count(*) FILTER (WHERE held AND NOT said) AS twins
        FROM (SELECT document.failed_at IS NOT NULL AS failed, count(node.id) > 0 AS held,
                     coalesce(bool_or((node.metadata ->> 'document_id')::bigint = document.id), false) AS said
              FROM htmseek_listings listing JOIN htmseek_documents document ON document.id = listing.document_id AND document.forgotten_at IS NULL
              LEFT JOIN htmseek_versions version ON version.document_id = document.id AND version.current
              LEFT JOIN htmseek_pieces piece ON piece.version_id = version.id
              LEFT JOIN nodes node ON node.id = piece.node_id AND node.deleted_at IS NULL
              WHERE listing.source_id = :source AND listing.gone_at IS NULL GROUP BY document.id) one
      SQL

      # @param collection [::Collection]
      # @param source [Integer] number of a source
      def initialize(collection, source)
        @collection = collection
        @source     = source
      end

      # @return [Hash, nil] listed: all that it has, waiting: and failed: those that are not in the memory,
      #   twins: those whose text another document has, that is found in their place; nil when it is not of the collection
      def to_h = (HTM.db.fetch(SQL, source: @source).first if @collection.sources_dataset.where(id: @source).any?)
    end
  end
end
