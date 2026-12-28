# frozen_string_literal: true

module Htmseek
  module Graph
    # Some documents of a collection, and what hangs on them: their pieces, the
    # propositions taken from these, and what all of them name and are filed under
    class Part
      # Which rows of each kind belong to it. Lines between two memories need both.
      LIMITS = {
        documents:     ->(part) { { Sequel[:htmseek_documents][:id] => part.documents } },
        pieces:        ->(part) { { document_id: part.documents } },
        listings:      ->(part) { { document_id: part.documents } },
        memories:      ->(part) { { id: part.memories } },
        entities:      ->(part) { { id: part.entities } },
        aliases:       ->(part) { { entity_id: part.entities } },
        tags:          ->(part) { { Sequel[:tags][:id] => part.on(:node_tags, :tag_id) } },
        robots:        ->(part) { { id: part.on(:robot_nodes, :robot_id) } },
        links:         ->(part) { { from_node_id: part.memories, to_node_id: part.memories } },
        mentions:      ->(part) { { node_id: part.memories } },
        taggings:      ->(part) { { node_id: part.memories } },
        relationships: ->(part) { { source_id: part.memories, target_id: part.memories } },
        robot_nodes:   ->(part) { { node_id: part.memories } }
      }.freeze

      # What is named, with every name that stands for the same: in whichever direction they were merged
      NAMED = <<~SQL
        WITH RECURSIVE named(id, merged_into_id) AS (
          SELECT entities.id, entities.merged_into_id FROM entities
          WHERE entities.namespace = :namespace AND entities.id IN (SELECT entity_id FROM node_entities WHERE node_id = ANY(:memories))
          UNION
          SELECT other.id, other.merged_into_id FROM entities other
          JOIN named ON other.id = named.merged_into_id OR other.merged_into_id = named.id
          WHERE other.namespace = :namespace
        ) SELECT id FROM named
      SQL

      attr_reader :documents

      # @param db [Sequel::Database]
      # @param namespace [String]
      # @param documents [Array<Integer>] ids
      def initialize(db, namespace, documents)
        @db        = db
        @namespace = namespace
        @documents = documents
      end

      # @param kind [Symbol] one of Rows::ROWS
      # @param rows [Sequel::Dataset]
      # @return [Sequel::Dataset] those of these documents only
      def limit(kind, rows) = rows.where(LIMITS.fetch(kind).call(self))

      # @return [Array<Integer>] pieces, and the propositions taken from them
      def memories
        @memories ||= begin
          pieces = Rows::HELD[@db, @namespace].where(document_id: documents).select_map(:node_id)
          taken  = HTM::Models::NodeLink.of_kind(:derived_from).where(to_node_id: pieces).select(:from_node_id)
          pieces | @db[:nodes].where(namespace: @namespace, deleted_at: nil, id: taken).select_map(:id)
        end
      end

      # @return [Array<Integer>]
      def entities
        @entities ||= @db.fetch(NAMED, namespace: @namespace, memories: Sequel.pg_array(memories, :bigint)).select_map(:id)
      end

      # @param table [Symbol] whose rows are about a memory
      # @param column [Symbol]
      # @return [Sequel::Dataset] the numbers there
      def on(table, column) = @db[table].where(node_id: memories).select(column)
    end
  end
end
