# frozen_string_literal: true

module Htmseek
  module Graph
    # Reads what a graph is built from out of an HTM database
    module Rows
      # What the rows of a table hang on, and by which column: only those of a
      # memory or an entity of the namespace are read
      OF_MEMORY = ->(column) { ->(table, home) { table.where(column => table.db[:nodes].where(namespace: home).select(:id)) } }
      OF_ENTITY = ->(table, home) { table.where(entity_id: table.db[:entities].where(namespace: home).select(:id)).order(:id) }

      # Which rows of a table are read, and in what order
      SCOPES = {
        own:       ->(table, home) { table.where(deleted_at: nil, namespace: home).order(:id) },
        names:     OF_ENTITY,
        links:     ->(table, home) { OF_MEMORY[:from_node_id][table, home].order(:id) },
        likeness:  ->(table, home) { OF_MEMORY[:source_id][table, home].order(:id) },
        kept:      ->(table, home) { OF_MEMORY[:node_id][table.where(deleted_at: nil), home].order(:id) },
        different: ->(table, home) { OF_MEMORY[:node_id][table, home].distinct.order(:node_id, :entity_id) },
        # HTMseek and HTM's teams do not count as readers of articles
        readers:   lambda do |table, home|
          table.exclude(Sequel.like(:name, "Atlas%", "htm-robots:%")).where(id: OF_MEMORY[:node_id][table.db[:robot_nodes], home].select(:robot_id)).order(:id)
        end
      }.freeze

      # The rows a graph is built from: table, scope and columns of each kind
      ROWS = {
        memories:      [ :nodes, :own, %i[id content metadata occurred_at] ],
        entities:      [ :entities, :own, %i[id name entity_type merged_into_id] ],
        aliases:       [ :entity_aliases, :names, %i[entity_id alias] ],
        tags:          [ :tags, :own, %i[id name vocabulary_term_id] ],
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
      # @return [Hash{Symbol => Array<Hash>}] the rows of each kind
      def read(db, namespace: HTM::Namespace.home)
        ROWS.transform_values { |(table, scope, columns)| SCOPES.fetch(scope).call(db[table], namespace).select(*columns).all }
      end
    end
  end
end
