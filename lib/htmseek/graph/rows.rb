# frozen_string_literal: true

module Htmseek
  module Graph
    # Reads what a graph is built from out of an HTM database
    module Rows
      # Which rows of a table are read, and in what order
      SCOPES = {
        all:       ->(table, _namespace) { table.order(:id) },
        kept:      ->(table, _namespace) { table.where(deleted_at: nil).order(:id) },
        own:       ->(table, namespace) { table.where(deleted_at: nil, namespace:).order(:id) },
        # HTMseek and HTM's teams do not count as readers of articles
        readers:   ->(table, _namespace) { table.exclude(Sequel.like(:name, "Atlas%", "htm-robots:%")).order(:id) },
        different: ->(table, _namespace) { table.distinct.order(:node_id, :entity_id) }
      }.freeze

      # The rows a graph is built from: table, scope and columns of each kind
      ROWS = {
        memories:      [ :nodes, :own, %i[id content metadata occurred_at] ],
        entities:      [ :entities, :own, %i[id name entity_type merged_into_id] ],
        aliases:       [ :entity_aliases, :all, %i[entity_id alias] ],
        tags:          [ :tags, :own, %i[id name vocabulary_term_id] ],
        robots:        [ :robots, :readers, %i[id name] ],
        links:         [ :node_links, :all, %i[from_node_id to_node_id] ],
        mentions:      [ :node_entities, :different, %i[node_id entity_id] ],
        taggings:      [ :node_tags, :kept, %i[node_id tag_id] ],
        relationships: [ :node_relationships, :all, %i[source_id target_id origin weight] ],
        robot_nodes:   [ :robot_nodes, :kept, %i[robot_id node_id] ]
      }.freeze

      module_function

      # @param db [Sequel::Database]
      # @param namespace [String] HTMseek keeps its own notes in another one
      # @return [Hash{Symbol => Array<Hash>}] the rows of each kind
      def read(db, namespace: HTM::Namespace.home)
        ROWS.transform_values { |(table, scope, columns)| SCOPES.fetch(scope).call(db[table], namespace).select(*columns).all }
      end
    end
  end
end
