# frozen_string_literal: true

require_relative "plugin_helper"
require "open3"

# What a plugin may name of the core: every plugin keeps to it, and so do its own tests, with no exception. A
# plugin under plugins/ has its tests in test/plugins/<its name>; one that is a gem of the bundle brings them in
# its folder test/, and is read here as it is locked, whatever HTMSEEK_PLUGINS says: a change of the core that
# takes a name away from it fails here.
# Each has a class with a name of its own, which the workers of a run in parallel know a test by: NamesOfAuthorsTest
module NamedPlugins
  HERE = Pathname(__dir__)

  # @param folder [Pathname] plugins/
  # @param gems [Hash{String => Pathname}] see Htmseek::Plugins.gems
  # @return [Hash{String => Array(Pathname, Pathname)}] short name => the folder of the plugin, and that of its own tests. A
  #   folder without an entry file is no plugin: what was left over of one does not hide the gem of its name
  def self.all(folder: HERE.join("../../plugins").expand_path, gems: Htmseek::Plugins.gems)
    inside = folder.children.select { it.glob("lib/htmseek-*.rb").any? }.to_h { [ it.basename.to_s, [ it, HERE.join("../plugins", it.basename).expand_path ] ] }
    gems.to_h { |name, home| [ name.delete_prefix("htmseek-"), [ home, home.join("test") ] ] }.merge(inside).sort.to_h
  end
end

NamedPlugins.all.each do |name, (plugin, own)|
  tests = Class.new(Minitest::Test) do
    include Htmseek::Contracts::Names

    define_method(:folder) { plugin }
    define_method(:tests)  { own }
  end
  Object.const_set("NamesOf#{name.capitalize}Test", tests)
end

class NamedPluginsTest < Minitest::Test
  def test_a_plugin_is_a_folder_of_plugins_with_its_tests_in_the_application_or_a_gem_that_brings_them
    Dir.mktmpdir do |base|
      folder = Pathname(base).join("plugins").tap { it.join("files/lib").mkpath && it.join("web").mkpath }
      folder.join("files/lib/htmseek-files.rb").write("")
      all    = NamedPlugins.all(folder:, gems: { "htmseek-web" => Pathname("/gems/htmseek-web-abc") })

      assert_equal %w[files web], all.keys
      assert_equal [ folder.join("files"), NamedPlugins::HERE.join("../plugins/files").expand_path ], all["files"]
      assert_equal [ Pathname("/gems/htmseek-web-abc"), Pathname("/gems/htmseek-web-abc/test") ], all["web"]
    end
  end

  def test_the_gem_of_the_websites_is_read_here
    assert defined?(NamesOfWebTest), "htmseek-web is not in the bundle"
  end

  # The one with scripts: they are served below /plugins/authors, whatever Bundler calls the folder of the gem
  def test_the_gem_of_the_authors_is_read_here_with_its_scripts
    assert defined?(NamesOfAuthorsTest), "htmseek-authors is not in the bundle"
    assert_equal "authors", Htmseek::Contracts::Names.name_of(Htmseek::Plugins.gems.fetch("htmseek-authors"))
    refute_empty Htmseek::Plugins.gems.fetch("htmseek-authors").glob("public/plugins/authors/*.js")
  end

  def test_the_gems_of_the_folders_and_of_the_vaults_are_read_here
    assert defined?(NamesOfFilesTest), "htmseek-files is not in the bundle"
    assert defined?(NamesOfObsidianTest), "htmseek-obsidian is not in the bundle"
  end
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
  def failing(given = {}, tests: nil, as: "shed", **named)
    files = given.merge(named)
    Dir.mktmpdir do |base|
      folder, beside = Pathname(base).join("plugins", as), Pathname(base).join("test/plugins/shed")
      { folder => files, beside => tests.to_h }.each { |place, texts| texts.each { |path, text| place.join(path).tap { it.dirname.mkpath }.write(text) } }
      bench = Class.new { include Minitest::Assertions, Names; attr_accessor :assertions }.new.tap { it.assertions = 0 }
      bench.define_singleton_method(:folder) { folder }
      bench.define_singleton_method(:tests) { beside } if tests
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
    [ "x[:htmseek_documents]", "run('select 1 from htmseek_pieces')", "run(<<~SQL)\n  SELECT id\n  FROM nodes\nSQL", "run(\"delete from \#{x} where id in (select node_id from node_tags)\")",
      "run('SELECT d.title FROM htmseek_documents d WHERE d.id = 1')", "run(\"setval('htmseek_documents_id_seq', 1)\")", "x.join(:htmseek_versions, id: :version_id)",
      "run('select count(*) from htmseek_of_tomorrow')", "run('INSERT INTO users (id) VALUES (1)')", "run('update nodes set content = 1')", "run('DELETE FROM sessions')",
      "run('select t.name from shed_tools t join tags g on g.id = t.tag_id')", "run('drop table if exists feeds')", "run('TRUNCATE TABLE articles')",
      "run('select id, name from tags order by name')", "run('select distinct name from tags')", "x.from('htmseek_documents.id')" ].each do |code|
      assert_equal %i[test_it_names_no_table_that_is_not_its_own], failing("lib/shed.rb" => code, "lib/tasks/shed.rake" => code), code
    end
  end

  # What reading cannot tell from a statement is a text that is one, word for word. docs/writing-plugins/limits.md says so
  def test_a_label_that_is_a_statement_word_for_word_is_taken_for_one
    assert_equal %i[test_it_names_no_table_that_is_not_its_own], failing("lib/shed.rb" => "say('Delete from tags')")
  end

  # What an honest author writes: sentences with the words that statements are made of, and names with the core's prefix in them
  def test_a_sentence_is_no_statement_and_a_name_is_no_table
    [ "Could not update feeds: PubMed did not answer.", "Create a list of names from articles of this author", "Take what you need from tags and nodes.",
      "Select the articles from feeds you trust", "Delete the old sessions, then insert your notes into articles of your own.", "Update users about what was dropped from the table",
      "Join nodes on a walk", "htmseek_shed/version", "htmseek_shed", "plugins/htmseek_shed/tools.js", "The tags of these nodes were read from sessions of other users.",
      "No articles were selected from feeds.", "htmseek_documents_of_mine", "Select a tag from tags", "Select a tag. Then remove it from tags" ].each do |sentence|
      assert_empty failing("lib/shed.rb" => "say(#{sentence.inspect}); x[:shed_tools]; y(:#{sentence[/\A[a-z_]+\z/] || "tool"})"), sentence
    end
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

  # Bundler names the folder of a gem that comes from a repository htmseek-shed-<revision>, and its files are
  # served below /plugins/shed all the same: the name is that of the entry file
  def test_a_plugin_is_named_by_its_entry_file_and_not_by_its_folder
    bundled = "htmseek-shed-0a1b2c3d4e5f"
    own     = { "lib/htmseek-shed.rb" => "", "public/plugins/shed/tools.js" => "import { saw } from '/plugins/shed/saw.js'; import { one } from './one.js';" }

    assert_empty failing(own, as: bundled)
    assert_equal %i[test_its_scripts_import_only_the_file_for_plugins], failing(own.merge("public/plugins/shed/more.js" => "import { h } from '/plugins/#{bundled}/saw.js';"), as: bundled)
    assert_equal %i[test_its_scripts_import_only_the_file_for_plugins], failing(own.merge("public/plugins/shed/more.js" => "import { h } from '../authors/names.js';"), as: bundled)
    assert_equal "shed", Names.name_of(Pathname("/nowhere/plugins/shed")), "a folder without an entry file is named as it is"
  end

  # The files of a plugin are served below /plugins/<its name>: what a relative path reaches above that is the core's, or another plugin's
  def test_a_relative_path_that_leaves_the_plugin_s_folder_is_the_core_s
    [ "import { h } from '../../js/ui.js';", "import { h } from './../../js/ui.js';", "import { h } from '../authors/names.js';", "const ui = await import('../../../public/js/ui.js');",
      "export { h } from './parts/../../../js/ui.js';" ].each do |code|
      assert_equal %i[test_its_scripts_import_only_the_file_for_plugins], failing("public/plugins/shed/tools.js" => code), code
      assert_equal %i[test_its_scripts_import_only_the_file_for_plugins], failing("public/plugins/shed/parts/more.js" => code.sub("'.", "'../.")), "#{code} one folder down"
    end
    assert_empty failing("public/plugins/shed/parts/more.js" => "import { tools } from '../tools.js'; import { one } from './one.js'; import { two } from '../parts/two.js';")
  end

  def test_a_plugin_s_tests_are_held_to_the_same_list_and_may_use_the_contracts
    ours = { "lib/htmseek/shed.rb" => ALLOWED, "public/plugins/shed/tools.js" => SCRIPT }
    fine = <<~RUBY
      class ShedTest < Minitest::Test
        include Htmseek::Contracts::Source
        def search = Htmseek::Contracts::Searches.of([ 1, 2 ], values: { "tool" => { "saw" => 2 } })
        def test_tools = assert_equal 2, Htmseek::Shed.limit + ActiveSupport::TestCase.name.size
      end
    RUBY
    script = "import test from 'node:test';\nimport { tools } from '../../../plugins/shed/public/plugins/shed/tools.js';\nimport { made } from './support/made.mjs';"

    assert_empty failing(ours, tests: { "shed_test.rb" => fine, "tools_test.mjs" => script })
    { "Htmseek::ResultSet.new(1, 2)" => :test_it_names_no_constant_of_the_core_that_is_not_public, "Document.first" => :test_it_names_no_constant_of_the_core_that_is_not_public,
      "HTM.db[:nodes].count" => :test_it_names_nothing_that_leads_to_a_database, "Htmseek.registry" => :test_it_asks_the_module_and_the_settings_only_what_is_public,
      "x('select id from htmseek_documents')" => :test_it_names_no_table_that_is_not_its_own }.each do |code, test|
      assert_equal [ test ], failing(ours, tests: { "support/shed_case.rb" => code }), code
    end
    [ "import { read } from '../../../public/js/query.js';", "import { h } from '/js/ui.js';", "import x from '../authors/support/x.mjs';" ].each do |code|
      assert_equal %i[test_its_scripts_import_only_the_file_for_plugins], failing(ours, tests: { "tools_test.mjs" => code }), code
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
