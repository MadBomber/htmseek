require "test_helper"
require_relative "../../lib/htmseek/contracts"

# The contract of names reads a plugin without a database, so it has the tables by name: these are the ones that are there
class PluginTablesTest < ActiveSupport::TestCase
  Names = Htmseek::Contracts::Names

  test "it knows every table of HTM and of the application" do
    there = (HTM.db.tables + ActiveRecord::Base.connection.tables).map(&:to_s).uniq
    own   = Htmseek.registry.plugins.flat_map(&:tables).map(&:prefix)

    assert_empty there.reject { |table| own.any? { table.start_with?(it) } } - Names::TABLES
    assert_predicate there.grep(Names::OWN_TABLE), :any?
  end
end
