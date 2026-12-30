# frozen_string_literal: true

require_relative "plugin_helper"
require "open3"

# What a plugin may name of the core: every plugin under plugins/ keeps to it, with no exception.
# Each has a class with a name of its own, which the workers of a run in parallel know a test by: NamesOfAuthorsTest
Pathname(__dir__).join("../../plugins").expand_path.children.select(&:directory?).sort.each do |plugin|
  tests = Class.new(Minitest::Test) do
    include Htmseek::Contracts::Names

    define_method(:folder) { plugin }
  end
  Object.const_set("NamesOf#{plugin.basename.to_s.capitalize}Test", tests)
end

# That the contract finds what is wrong, and lets through what is allowed
class NamesContractTest < Minitest::Test
  Names = Htmseek::Contracts::Names
  TESTS = Names.instance_methods.grep(/\Atest_/).sort.freeze

  ALLOWED = <<~RUBY
    require "htmseek/http"

    module Htmseek
      module Shed
        LIMIT = Search.limit
        FACET = Facet.new(key: "tool", label: "Tool", type: :text, ids: ->(collection, name, _limit) { Shed.of(collection)[name] })

        class Source < Htmseek::Source
          def list = Listing.new(entries: [ Entry.new(key: "a") ], complete: Http::Client.new.nil?)
        end

        def self.of(collection) = Library.of(collection).keep(:tools) { Tools.new("what you need, from tags of your own") }
        def self.adopt = Adopting.new(collection: {}, kind: "shed").call(documents: [ Adopting::Document.new(key: "a", title: "A", text: "a") ])
        def self.limit = Settings.section("shed")["limit"]
      end
    end

    class Htmseek::Shed::ToolsController < Htmseek::PluginController
      def index = answer { { tools: search.count("tool").values, root: ::Rails.root.to_s, other: Htmseek::Files::Note::LONGEST } }
    end

    Htmseek.register("htmseek-shed", title: "Shed", role: "Tools") { |plugin| plugin.facets Htmseek::Shed::FACET }
  RUBY

  SCRIPT = <<~JS
    // import { h } from '/js/ui.js' is what it may not do
    import { h, plural } from '/js/plugin.js';
    import { tools } from './tools.js';
    export { more } from '/plugins/shed/more.js';
    const late = () => import('/plugins/shed/late.js');
  JS

  # @param files [Hash{String => String}] path => text
  # @return [Array<Symbol>] the tests of the contract that fail for a plugin of these files
  def failing(files)
    Dir.mktmpdir do |base|
      folder = Pathname(base).join("shed")
      files.each { |path, text| folder.join(path).tap { it.dirname.mkpath }.write(text) }
      bench = Class.new { include Minitest::Assertions, Names; attr_accessor :assertions }.new.tap { it.assertions = 0 }
      bench.define_singleton_method(:folder) { folder }
      TESTS.select { |test| fails?(bench, test) }
    end
  end

  def fails?(bench, test)
    bench.public_send(test)
    false
  rescue Minitest::Assertion
    true
  end

  def test_what_the_guide_lists_is_let_through
    assert_empty failing("lib/htmseek/shed.rb" => ALLOWED, "public/plugins/shed/tools.js" => SCRIPT)
  end

  def test_a_constant_of_the_core_that_is_not_public_is_found_however_it_is_written
    [ "Htmseek::ResultSet.new(1, 2)", "module Htmseek; class Shed; X = ResultSet::KEPT; end; end", "module Htmseek; LIMIT = Query::Filter; end", "::Document.first", "Narrowed",
      "class Htmseek::Shed < Api::BaseController; end", "module Htmseek; module Shed; def self.x = PerCollection.new; end; end", "class Htmseek::ResultSet; def more = 1; end",
      "Htmseek::Settings::Store", "Htmseek::PluginController::Limited", "rescue Htmseek::Query::Malformed => e" ].each do |code|
      assert_equal %i[test_it_names_no_constant_of_the_core_that_is_not_public], failing("lib/shed.rb" => code), code
    end
  end

  def test_what_leads_to_a_database_is_found
    [ "HTM.db", "module Htmseek; module Shed; def self.x = HTM::Models::Node.count; end; end", "Sequel.lit('1')", "::ActiveRecord::Base.connection", "PG.connect", "SQLite3::Database.new('x')" ].each do |code|
      assert_equal %i[test_it_names_nothing_that_leads_to_a_database], failing("app/controllers/shed_controller.rb" => code), code
    end
  end

  def test_a_table_that_is_not_the_plugin_s_own_is_found
    [ "x[:htmseek_documents]", "run('select 1 from htmseek_pieces')", "run(<<~SQL)\n  SELECT id\n  FROM nodes\nSQL", "run(\"delete from \#{x} where id in (select node_id from node_tags)\")" ].each do |code|
      assert_equal %i[test_it_names_no_table_that_is_not_its_own], failing("lib/shed.rb" => code, "lib/tasks/shed.rake" => code), code
    end
    assert_empty failing("lib/shed.rb" => "x[:shed_tools]; say('Take what you need from tags and nodes.')")
  end

  def test_asking_the_module_for_more_than_registering_is_found_and_so_is_reading_the_core_s_settings
    [ "Htmseek.registry.facets", "module Htmseek; module Shed; def self.x = Htmseek.registry; end; end", "Htmseek::Settings.section('core')", "module Htmseek; X = Settings.get(\"core\", \"limit\"); end" ].each do |code|
      assert_equal %i[test_it_asks_the_module_and_the_settings_only_what_is_public], failing("lib/shed.rb" => code), code
    end
  end

  def test_a_script_that_imports_another_file_of_the_core_is_found
    [ "import { h } from '/js/ui.js';", "import {\n  h,\n  count\n} from \"/js/ui.js\";", "export { asView } from '/js/observatory/extension.js';", "import '/js/main.js';",
      "const ui = await import('/js/ui.js');", "const ui = await import(path);", "import { h } from '/plugins/authors/people.js';", "import vega from '/vendor/vega.js';" ].each do |code|
      assert_equal %i[test_its_scripts_import_only_the_file_for_plugins], failing("public/plugins/shed/tools.js" => code), code
    end
  end

  def test_a_name_means_what_the_innermost_scope_knows_it_as
    own   = Set["Htmseek", "Htmseek::Shed", "Htmseek::Shed::Source", "Htmseek::Shed::Query"]
    named = ->(name, *scopes) { Names.meaning(Names::Named.new(name:, scopes:, file: "x.rb", line: 1), own) }

    assert_equal [ :own, "Htmseek::Shed::Source" ], named.call("Source", "Htmseek", "Shed")
    assert_equal [ :core, "Htmseek::Source" ], named.call("Source", "Htmseek")
    assert_equal [ :core, "Source" ], named.call("::Source", "Htmseek", "Shed")
    assert_equal [ :own, "Htmseek::Shed::Query" ], named.call("Query", "Htmseek", "Shed", "Tools")
    assert_equal [ :core, "Htmseek::Query::Filter" ], named.call("Query::Filter", "Htmseek")
    assert_equal [ :other, "Files::Note" ], named.call("Files::Note", "Htmseek", "Shed")
    assert_equal [ :other, "Htmseek::Files::Note" ], named.call("Htmseek::Files::Note")
    assert_equal [ :other, "Set" ], named.call("Set", "Htmseek", "Shed")
    assert_equal [ :core, "Htmseek" ], named.call("Htmseek")
  end

  def test_the_classes_of_the_plugin_api_are_public_with_all_below_them_and_the_rest_of_the_core_is_not
    assert Names.public?("Htmseek::Facet") && Names.public?("Htmseek::View::SLOTS") && Names.public?("Htmseek::Search::Counted") && Names.public?("Htmseek::Http::Client")
    refute Names.public?("Htmseek::ResultSet") || Names.public?("Htmseek::Settings::Store") || Names.public?("Htmseek::Registry") || Names.public?("Document")
    assert_operator Names.core.size, :>, 500
  end
end

# The list for people, and the file for scripts, say what the contract holds the plugins to
class NamesListTest < Minitest::Test
  Names = Htmseek::Contracts::Names
  ROOT  = Names::ROOT
  GUIDE = ROOT.join("docs/writing-plugins/api.md").read

  %w[search library adopting].each { require_relative "../../lib/htmseek/#{it}" }

  def test_the_guide_names_every_constant_and_every_call_that_is_public
    wanted = [ *Names::PUBLIC, *Names::ALONE, *Names::CALLS.map { "Htmseek.#{it}" }, Names::SCRIPT, "lib/htmseek/plugin_api" ]

    assert_empty wanted.reject { GUIDE.include?("`#{it}") }, "docs/writing-plugins/api.md does not name these"
  end

  def test_the_guide_says_every_method_of_what_a_plugin_is_given
    { "search" => Htmseek::Search, "library" => Htmseek::Library }.each do |name, given|
      methods = given.public_instance_methods(false).map { "#{name}.#{it}" } + (given.singleton_methods(false) - %i[new]).map { "#{given}.#{it}" }

      assert_empty methods.reject { GUIDE.include?("`#{it}") }, "docs/writing-plugins/api.md does not say what these return"
    end
    values = Htmseek::Adopting.constants.map { "Htmseek::Adopting::#{it}" } + Htmseek::Adopting.singleton_methods(false).map { "Htmseek::Adopting.#{it}" }
    assert_empty values.reject { GUIDE.include?("`#{it}") }, "docs/writing-plugins/api.md does not name these"
  end

  def test_the_file_for_scripts_exports_what_the_list_says_and_the_guide_says_each
    assert_equal Names::SCRIPT_NAMES, Htmseek::Contracts::Exports.of(ROOT.join("public#{Names::SCRIPT}").read).sort
    assert_empty Names::SCRIPT_NAMES.reject { GUIDE.match?(/`#{it}[`(]/) }, "docs/writing-plugins/api.md does not say these"
  end

  def test_the_file_for_scripts_does_what_its_head_says
    skip "node is not installed" unless system("node", "--version", out: File::NULL, err: File::NULL)
    output, status = Open3.capture2e("node", "--no-warnings", "--test", ROOT.join("test/htmseek/plugin_test.mjs").to_s)

    assert_predicate status, :success?, output
  end
end
