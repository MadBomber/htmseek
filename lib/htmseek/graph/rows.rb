# frozen_string_literal: true

require_relative "part"

module Htmseek
  module Graph
    # Reads what a graph is built from out of an HTM database
    module Rows
      # What the rows of a table hang on, and by which column: only those of a
      # memory of the namespace are read
      OF_MEMORY = ->(column) { ->(table, home) { table.where(column => table.db[:nodes].where(namespace: home).select(:id)) } }

      # The documents of the collection that has the namespace, without the forgotten ones
      LIVE = ->(db, home) { db[:htmseek_documents].where(forgotten_at: nil, collection_id: db[:htmseek_collections].where(namespace: home).select(:id)) }

      # The pieces of their current texts whose memories are there
      HELD = lambda do |db, home|
        db[:htmseek_pieces].join(:htmseek_versions, { id: :version_id, current: true })
                           .where(document_id: LIVE[db, home].select(:id), node_id: db[:nodes].where(deleted_at: nil, namespace: home).select(:id))
      end

      # Which rows of a table are read, and in what order
      SCOPES = {
        own:       ->(table, home) { table.where(deleted_at: nil, namespace: home).order(:id) },
        # A memory that holds a text is known by its document, and not for itself
        said:      ->(table, home) { table.where(deleted_at: nil, namespace: home).exclude(id: table.db[:htmseek_pieces].select(:node_id)).order(:id) },
        texts:     lambda do |table, home|
          held = HELD[table.db, home].select(:document_id)
          table.join(:htmseek_versions, { document_id: :id, current: true }).where(document_id: held).order(:document_id)
        end,
        held:      ->(table, home) { HELD[table.db, home].order(:document_id, :position) },
        listed:    ->(table, home) { table.where(gone_at: nil, document_id: LIVE[table.db, home].select(:id)).order(:document_id, :source_id) },
        filed:     lambda do |table, home|
          table.left_join(:vocabulary_terms, id: :vocabulary_term_id).where(Sequel[:tags][:deleted_at] => nil, Sequel[:tags][:namespace] => home).order(Sequel[:tags][:id])
        end,
        names:     ->(table, home) { table.where(entity_id: table.db[:entities].where(namespace: home).select(:id)).order(:id) },
        links:     ->(table, home) { OF_MEMORY[:from_node_id][table, home].order(:id) },
        likeness:  ->(table, home) { OF_MEMORY[:source_id][table, home].order(:id) },
        kept:      ->(table, home) { OF_MEMORY[:node_id][table.where(deleted_at: nil), home].order(:id) },
        different: ->(table, home) { OF_MEMORY[:node_id][table, home].distinct.order(:node_id, :entity_id) },
        # HTMseek and HTM's teams do not count as readers of documents
        readers:   lambda do |table, home|
          table.exclude(Sequel.like(:name, "Atlas%", "htm-robots:%")).where(id: OF_MEMORY[:node_id][table.db[:robot_nodes], home].select(:robot_id)).order(:id)
        end
      }.freeze

      # The rows a graph is built from: table, scope and columns of each kind
      ROWS = {
        documents:     [ :htmseek_documents, :texts, [ Sequel[:htmseek_documents][:id], *%i[kind key title text address date facets details] ] ],
        pieces:        [ :htmseek_pieces, :held, %i[node_id document_id position] ],
        listings:      [ :htmseek_listings, :listed, %i[document_id source_id] ],
        memories:      [ :nodes, :said, %i[id content] ],
        entities:      [ :entities, :own, %i[id name entity_type merged_into_id] ],
        aliases:       [ :entity_aliases, :names, %i[entity_id alias] ],
        tags:          [ :tags, :filed, [ Sequel[:tags][:id], Sequel[:tags][:name], :vocabulary ] ],
        robots:        [ :robots, :readers, %i[id name] ],
        links:         [ :node_links, :links, %i[from_node_id to_node_id] ],
        mentions:      [ :node_entities, :different, %i[node_id entity_id] ],
        taggings:      [ :node_tags, :kept, %i[node_id tag_id] ],
        relationships: [ :node_relationships, :likeness, %i[source_id target_id origin weight] ],
        robot_nodes:   [ :robot_nodes, :kept, %i[robot_id node_id] ]
      }.freeze

      module_function

      # @param db [Sequel::Database]
      # @param namespace [String] that of a collection; the robots' notes about it are in another one
      # @param documents [Array<Integer>, nil] only these and what hangs on them, see Part; nil: all
      # @return [Hash{Symbol => Array<Hash>}] the rows of each kind
      def read(db, namespace: HTM::Namespace.home, documents: nil)
        part = Part.new(db, namespace, documents) if documents
        ROWS.to_h do |kind, (table, scope, columns)|
          rows = SCOPES.fetch(scope).call(db[table], namespace)
          rows = part.limit(kind, rows) if part
          rows = rows.select(*columns).all
          [ kind, kind == :tags ? FreeTags.named(rows, home: namespace) : rows ]
        end
      end
    end
  end
end
