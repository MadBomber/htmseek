# frozen_string_literal: true

require_relative "test_helper"
require "yaml"

# HTM's models keep to the namespace by themselves; a query without them does
# not. Each one in the application must name the namespace, or be listed in
# raw_queries/ with the reason why it need not.
class RawQueriesTest < Minitest::Test
  # Each owner has a file of their own, so that two people never edit the same one
  FILES = Dir[File.join(__dir__, "raw_queries/*.yml")].sort.freeze
  # file and table (or fetch) => why it cannot bring what is of another collection
  FINE  = FILES.map { YAML.safe_load_file(it) }.reduce { |all, own| all.merge(own) { |name, *| raise "#{name} is listed twice" } }.freeze
  QUERY = /\bdb\[:?(\w*)|\bdb\.(fetch|run)\b/
  LINES = 14 # of a query, in which the namespace must be named

  def self.queries
    Dir.glob("{app,lib,plugins}/**/*.rb", base: Rails.root).sort.flat_map do |file|
      lines = Rails.root.join(file).readlines
      lines.each_with_index.filter_map do |line, at|
        table = line[QUERY] && ($1.presence || $2 || "fetch") or next
        next if line.strip.start_with?("#")

        [ "#{file} #{table}", at + 1, lines[at, LINES].take_while { !it.strip.empty? }.join ]
      end
    end
  end

  def test_every_query_beside_the_models_keeps_to_the_namespace
    loose = self.class.queries.reject { |name, _, text| FINE.key?(name) || text.match?(/namespace/i) }

    assert_empty loose.map { |name, line, _| "#{name}, line #{line}" }, "these name no namespace"
  end

  def test_nothing_is_listed_that_is_not_there
    assert_empty FINE.keys - self.class.queries.map(&:first)
  end
end
