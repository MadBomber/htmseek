# frozen_string_literal: true

require "htm/node_view"

module Htmseek
  class Reader
    # What the Reader asks the database: HTM's own knowledge of a memory
    module Facts
      NEIGHBOURS = <<~SQL
        SELECT near.id, max(near.similarity) AS similarity
        FROM nodes self CROSS JOIN LATERAL (
          SELECT other.id, 1 - (other.embedding <=> self.embedding) AS similarity
          FROM nodes other
          WHERE other.namespace = self.namespace AND other.id <> ALL(?) AND other.deleted_at IS NULL AND other.embedding IS NOT NULL
            AND EXISTS (SELECT 1 FROM htmseek_pieces piece WHERE piece.node_id = other.id)
          ORDER BY other.embedding <=> self.embedding LIMIT ?) near
        WHERE self.id = ANY(?) AND self.embedding IS NOT NULL
        GROUP BY near.id ORDER BY max(near.similarity) DESC, near.id
      SQL

      module_function

      # @param id [Integer] a node's
      # @return [Hash] how HTM knows and uses the memory
      def memory(id)
        node   = HTM::NodeView.node_with_tags(id) or return {}
        detail = HTM::NodeView.node_detail(node)
        vector = detail[:metadata].to_h.dig("enrichment", "embedding").to_h
        { **detail.slice(:id, :status, :epistemic_status, :confidence, :access_count, :restated_count, :token_count, :created_at, :last_accessed, :evidence,
                         :conflicts, :embedding_dimension),
          known: HTM::Epistemics::WORDS[detail[:epistemic_status]], model: vector["model"], embedded_at: vector["at"] }
      end

      # @param ids [Integer, Array<Integer>]
      # @return [Array<Array(String, Integer)>] the entity mentions HTM found in the memories
      def surfaces(ids) = HTM.db[:node_entities].where(node_id: ids).order(Sequel.desc(:confidence), :id).select_map(%i[surface_text entity_id])

      # @param ids [Array<Integer>] the memories of a text
      # @param limit [Integer] for each of them
      # @return [Hash{Integer => Float}] the other pieces of texts with the closest embeddings, the closest first
      def neighbours(ids, limit: 20)
        own = Sequel.pg_array(ids, :bigint)
        Memory::VectorIndex.trusted(ids, wanted: limit + ids.size) { HTM.db[NEIGHBOURS, own, limit, own].to_hash(:id, :similarity) }
      end

      # @return [Array<Hash>] HTM's related entities: id, name, type and weight, the memories that name both
      def related(id) = Memory.with { |htm| htm.related_entities(id, limit: 12) }

      # @param paths [Array<String>] places in the tree of a vocabulary
      # @param vocabulary [String, nil] nil: any
      # @return [Hash{String => Hash}] path => label, code (the term's identifier), synonyms, elsewhere (its other places); of an open one the label only
      def terms(paths, vocabulary = nil)
        return FreeTags::Names.last(paths).transform_values { { label: it } } if FreeTags.vocabulary(vocabulary)

        HTM.db[:vocabulary_terms].where({ vocabulary:, path: paths }.compact).to_h { |row| [ row[:path], term(row) ] }
      end

      # @param row [Hash] of vocabulary_terms
      def term(row)
        { label: row[:label], code: row[:external_id], synonyms: row[:synonyms].to_a, elsewhere: row[:extra_paths].map { TagPath.in_words(it) } }
      end
    end
  end
end
