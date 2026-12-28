# frozen_string_literal: true

require "htm/node_view"

module Htmseek
  class Reader
    # What the Reader asks the database: HTM's own knowledge of a memory
    module Facts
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

      # @return [Array<Array(String, Integer)>] the entity mentions HTM found in a memory
      def surfaces(id) = HTM.db[:node_entities].where(node_id: id).order(Sequel.desc(:confidence), :id).select_map(%i[surface_text entity_id])

      # @return [Hash{Integer => Float}] the articles with the closest embeddings, the closest first
      def neighbours(id, limit: 20)
        HTM.db[<<~SQL, id, JSON.generate(Origin::PUBMED), limit].to_hash(:id, :similarity)
          SELECT other.id, 1 - (other.embedding <=> self.embedding) AS similarity
          FROM nodes self JOIN nodes other ON other.id <> self.id AND other.namespace = self.namespace
          WHERE self.id = ? AND other.deleted_at IS NULL AND other.metadata @> ?::jsonb AND other.embedding IS NOT NULL AND self.embedding IS NOT NULL
          ORDER BY other.embedding <=> self.embedding LIMIT ?
        SQL
      end

      # @return [Array<Hash>] HTM's related entities: id, name, type and weight, the memories that name both
      def related(id) = Memory.with { |htm| htm.related_entities(id, limit: 12) }

      # @param paths [Array<String>] places in the MeSH tree
      # @return [Hash{String => Hash}] path => label, code (the heading's identifier), synonyms, elsewhere (its other places)
      def terms(paths)
        HTM.db[:vocabulary_terms].where(vocabulary: "mesh", path: paths).to_h { |row| [ row[:path], term(row) ] }
      end

      # @param row [Hash] of vocabulary_terms
      def term(row)
        { label: row[:label], code: row[:external_id], synonyms: row[:synonyms].to_a, elsewhere: row[:extra_paths].map { TagPath.in_words(it) } }
      end
    end
  end
end
