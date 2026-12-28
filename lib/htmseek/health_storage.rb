# frozen_string_literal: true

module Htmseek
  module Health
    # The tables of the database and what they weigh
    module Storage
      TABLES = { "Memories and their vectors" => %w[nodes], "Links between memories" => %w[node_relationships node_links], "Terms of vocabularies" => %w[vocabulary_terms],
                 "Lists of official names" => %w[authority_records entity_identifiers], "Tags" => %w[tags node_tags],
                 "Entities" => %w[entities entity_aliases node_entities profile_entries], "Recalls" => %w[recall_logs robot_nodes robots] }.freeze

      module_function

      # @return [Array<Hash>] the tables and what they weigh, heaviest first
      def read(db)
        rows = db.fetch(<<~SQL).all
          SELECT relname AS name, pg_total_relation_size(relid) AS bytes, pg_indexes_size(relid) AS indexes FROM pg_stat_user_tables ORDER BY 2 DESC
        SQL
        heaps = rows.group_by { heap(it[:name]) }.map { |name, tables| { name:, **weight(tables) } }
        heaps.sort_by { -it[:bytes] }
      end

      # @param tables [Array<Hash>]
      # @return [Hash] bytes: and indexes: of all of them
      def weight(tables) = %i[bytes indexes].to_h { |part| [ part, tables.sum { it[part] } ] }

      # @return [String] what a table is counted under
      def heap(table)
        name, = TABLES.find { |_name, tables| tables.include?(table) }
        name || "Everything else"
      end
    end
  end
end
