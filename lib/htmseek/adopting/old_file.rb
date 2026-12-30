# frozen_string_literal: true

require "sequel"

module Htmseek
  class Adopting
    # The tables that documents were in before: a SQLite file, which is only read
    #
    #   Htmseek::Adopting::OldFile.new("storage/development.sqlite3").rows(:feeds)   # => [{ "id" => 1, "name" => "Knees", ... }]
    class OldFile
      # @return [String] the file of the application's own database, where they were unless somebody says otherwise
      def self.own = ActiveRecord::Base.connection_db_config.database

      # @param file [String]
      def initialize(file = OldFile.own) = @file = file

      # @param table [Symbol]
      # @return [Array<Hash>] its rows by id, with String keys and times as UTC; none when there is no such table
      def rows(table)
        Sequel.sqlite(@file, readonly: true, timezone: :utc) do |db|
          db.table_exists?(table) ? db[table].order(:id).map { it.transform_keys(&:to_s) } : []
        end
      end
    end
  end
end
