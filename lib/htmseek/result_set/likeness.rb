# frozen_string_literal: true

module Htmseek
  class ResultSet
    # The documents that are most like one, by the embeddings that are there: no
    # model is asked
    module Likeness
      PIECES = 3   # of the document, from its beginning
      NEAR   = 100 # pieces of others for each of these
      MOST   = 50  # documents

      # The nearest pieces of others, and the best of each document. The namespace is that of the document's own memories.
      SQL = <<~SQL
        SELECT version.document_id AS id FROM (
          SELECT node.namespace, node.embedding FROM nodes node WHERE node.id IN :first AND node.embedding IS NOT NULL
        ) self
        CROSS JOIN LATERAL (
          SELECT other.id, 1 - (other.embedding <=> self.embedding) AS similarity FROM nodes other
          WHERE other.namespace = self.namespace AND other.id NOT IN :own AND other.deleted_at IS NULL AND other.embedding IS NOT NULL
            AND other.metadata ? 'document_id'
          ORDER BY other.embedding <=> self.embedding LIMIT :near
        ) near
        JOIN htmseek_pieces piece ON piece.node_id = near.id
        JOIN htmseek_versions version ON version.id = piece.version_id AND version.current AND version.document_id <> :document
        GROUP BY version.document_id ORDER BY max(near.similarity) DESC, version.document_id LIMIT :most
      SQL

      module_function

      # @param document [Integer]
      # @param collection [#id]
      # @return [Array<Integer>, nil] the nearest first; nil for a document that is not there, or has no embedding yet
      def of(document, collection)
        own   = nodes(document, collection)
        first = own.first(PIECES)
        return if HTM::Models::Node.where(id: first).exclude(embedding: nil).empty?

        Memory::VectorIndex.trusted(first, wanted: NEAR + own.size) { HTM.db.fetch(SQL, first:, own:, near: NEAR, document:, most: MOST).select_map(:id) }
      end

      # @return [Array<Integer>] the memories of its current text, in order
      def nodes(document, collection)
        HTM.db[:htmseek_pieces].join(:htmseek_versions, { id: :version_id, current: true })
                               .join(:htmseek_documents, { id: Sequel[:htmseek_versions][:document_id], forgotten_at: nil, collection_id: collection.id })
                               .where(document_id: document).order(:position).select_map(:node_id)
      end
    end
  end
end
