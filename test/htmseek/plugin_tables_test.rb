require "test_helper"
require_relative "../../lib/htmseek/contracts"

# The contract of names reads a plugin without a database, so it has the tables by name: these are the ones that are there
class PluginTablesTest < ActiveSupport::TestCase
  Names = Htmseek::Contracts::Names

  test "it knows every table of HTM and of the application" do
    there      = (HTM.db.tables + ActiveRecord::Base.connection.tables).map(&:to_s).uniq
    core, rest = there.partition { it.start_with?("#{Htmseek::Tables::RESERVED}_") }
    plugins    = Htmseek.registry.plugins.flat_map(&:tables).map(&:prefix) - [ Htmseek::Tables::RESERVED ]

    assert_equal Names::CORE_TABLES, core.sort
    assert_empty rest.reject { |table| plugins.any? { table.start_with?("#{it}_") } } - Names::TABLES
    assert(core.all? { it.match?(/\A#{Names::OWN_TABLE}\z/) && "select 1 from #{it}x".match?(Names::STATEMENTS.first) })
  end
end
