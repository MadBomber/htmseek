# frozen_string_literal: true

require_relative "test_helper"
require "yaml"
require "support/plugin_code"

# HTM's models keep to the namespace by themselves; a query without them does
# not. Each one in the application must name the namespace, or be listed in
# raw_queries/ with the reason why it need not.
class RawQueriesTest < Minitest::Test
  # Each owner has a file of their own, so that two people never edit the same one
  FILES = Dir[File.join(__dir__, "raw_queries/*.yml")].sort.freeze
  # file, table (or fetch, get, ...) and, where a file has more of these, a word of its first line => why it
  # cannot bring what is of another collection
  FINE  = FILES.map { YAML.safe_load_file(it) }.reduce { |all, own| all.merge(own) { |name, *| raise "#{name} is listed twice" } }.freeze
  QUERY = /\bdb\[:?(\w*)|\bdb\.(fetch|run|get|from|select|dataset)\b|\bdb\s*(<<)/
  LINES = 14 # of a query, in which the namespace must be named

  # name - "file table"; text - its lines, without comments
  Found = Data.define(:name, :line, :text) do
    def fine?(entry) = entry == name || (entry.start_with?("#{name} ") && text.lines.first.include?(entry.delete_prefix("#{name} ")))
    def named? = text.match?(/namespace/i)
    def to_s = "#{name}, line #{line}"
  end

  # @param file [String]
  # @param text [String] what is in it
  # @return [Array<Found>] its queries
  def self.queries_in(file, text)
    lines = text.lines.map { it.sub(/^\s*#.*|\s#\s.*$/, "") }
    lines.each_with_index.filter_map do |line, at|
      table = line[QUERY] && ($1.presence || $2 || $3 || "fetch") or next

      Found.new(name: "#{file} #{table}", line: at + 1, text: lines[at, LINES].take_while { it.match?(/[^\n]/) }.join)
    end
  end

  def self.queries
    @queries ||= Dir.glob("{app,lib}/**/*.{rb,rake}", base: Rails.root).sort.flat_map { |file| queries_in(file, Rails.root.join(file).read) } + plugin_queries
  end

  # Those of the plugins, in plugins/ or in their gems: a file is named "htmseek-pubmed/lib/…" in raw_queries/
  def self.plugin_queries = PluginCode.files("{app,lib}/**/*.{rb,rake}").flat_map { |name, file| queries_in(name, file.read) }

  def loose = self.class.queries.reject(&:named?)

  def test_every_query_beside_the_models_keeps_to_the_namespace
    assert_empty loose.reject { |query| FINE.keys.any? { query.fine?(it) } }.map(&:to_s), "these name no namespace"
  end

  def test_nothing_is_listed_that_need_not_be
    assert_empty FINE.keys.reject { |entry| loose.any? { it.fine?(entry) } }
  end

  # Else the next query of that file and table would pass unread
  def test_an_entry_is_for_one_query
    wide = FINE.keys.to_h { |entry| [ entry, loose.select { it.fine?(entry) }.map(&:line) ] }.select { |_, lines| lines.many? }

    assert_empty wide, "add a word of the line to these"
  end

  def test_every_way_to_ask_is_seen
    asked = [ "db[:nodes].all", "@db.fetch(sql)", "HTM.db.get(x)", "db.from(:nodes)", "db << sql", "db.run(sql)", "HTM.db.select(1)" ]

    assert_equal %w[nodes fetch get from << run select], asked.flat_map { |line| self.class.queries_in("a.rb", line) }.map { it.name.delete_prefix("a.rb ") }
    assert_empty self.class.queries_in("a.rb", "# db[:nodes]\ntable.db\ndbs.get(1)")
  end

  def test_a_comment_names_no_namespace
    refute self.class.queries_in("a.rb", "db[:nodes].all # in the namespace\n# namespace\n").sole.named?
    assert self.class.queries_in("a.rb", "db[:nodes]\n  .where(namespace: x)").sole.named?
  end
end
