# frozen_string_literal: true

require_relative "test_helper"

# HTM's models keep to the namespace by themselves; a query without them does
# not. Each one in the application must name the namespace, or be listed here
# with the reason why it need not.
class RawQueriesTest < Minitest::Test
  # file and table (or fetch) => why it cannot bring what is of another collection
  FINE = {
    "lib/htmseek/health_notes.rb node_links"            => "links of notes that were read within their namespace",
    "lib/htmseek/health_storage.rb fetch"               => "how much room the whole database takes",
    "lib/htmseek/health_life.rb fetch"                  => "each lane names its namespace, see LANES",
    "lib/htmseek/health_numbers.rb authority_records"   => "the authorities are the same for all",
    "lib/htmseek/health_numbers.rb entity_identifiers"  => "of entities that were read within the namespace",
    "lib/htmseek/health_numbers.rb fetch"               => "the names of the vocabularies, which are the same for all",
    "lib/htmseek/health_numbers.rb vocabulary_terms"    => "the vocabularies are the same for all",
    "lib/htmseek/caretakers_bounds.rb node_links"       => "of memories of a case, which the queue found within its namespace",
    "lib/htmseek/caretakers/undo.rb nodes"              => "of a decision that was applied, whose memories the team checked",
    "lib/htmseek/caretakers/sides.rb node_tags"         => "of tags that were read within the namespace",
    "lib/htmseek/pubmed_affiliations.rb nodes"          => "an update of rows that .missing found within the namespace",
    "lib/htmseek/reader/facts.rb node_entities"         => "of a memory of the dataset",
    "lib/htmseek/reader/facts.rb vocabulary_terms"      => "the vocabularies are the same for all",
    "lib/htmseek/observatory/layout.rb nodes"           => "of memories of the dataset",
    "lib/htmseek/knowledge/readings.rb node_entities"   => "of propositions of the dataset",
    "lib/htmseek/graph/rows.rb robot_nodes"             => "OF_MEMORY limits it to memories of the namespace",
    "lib/htmseek/graph/rows.rb table"                   => "every one of SCOPES names the namespace",
    "plugins/pubmed/lib/htmseek/pubmed/old_tables.rb NAMES" => "the SQLite file from before there were collections",
    "plugins/pubmed/lib/htmseek/pubmed/adopted.rb nodes" => "a memory that was looked up within the namespace"
  }.freeze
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
