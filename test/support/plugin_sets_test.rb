require "test_helper"
require_relative "plugin_sets"
require "tmpdir"

class PluginSetsTest < ActiveSupport::TestCase
  GOOD = "Running 12 tests\n....\n12 runs, 40 assertions, 0 failures, 0 errors, 1 skips\n".freeze

  # What the real plugins declare, said here: this test also runs where only one of them is installed
  def registry
    @registry ||= Htmseek::Registry.new.tap do |made|
      made.register("htmseek-obsidian", title: "Obsidian") { it.needs "files" }
      made.register("htmseek-pubmed", title: "PubMed") { it.needs "biomedical" }
      made.register("htmseek-biomedical", title: "Biomedical") { it.needs "terms" }
      %w[files web terms].each { |name| made.register("htmseek-#{name}", title: name) { } }
    end
  end

  # A checkout in which files is a folder of plugins/ and nothing else is: the others are gems
  def checkout
    Dir.mktmpdir do |root|
      FileUtils.mkdir_p(File.join(root, "plugins/files"))
      yield root
    end
  end

  test "a set is the made-up plugins and one source, with what the source declares that it needs" do
    checkout do |root|
      assert_equal "test/fixtures/plugins:htmseek-web", PluginSets.folders("web", registry:, root:)
      assert_equal "test/fixtures/plugins:plugins/files:htmseek-obsidian", PluginSets.folders(:obsidian, registry:, root:)
    end
    assert_equal %w[files obsidian], PluginSets.plugins("obsidian", registry:)
  end

  test "a plugin is named by its folder in plugins/ when it has one, and else by its gem" do
    checkout { |root| assert_equal %w[plugins/files htmseek-web], %w[files web].map { PluginSets.place(it, root:) } }
  end

  test "the source of a set can be taken from a folder, and what it needs stays as it is installed" do
    checkout do |root|
      assert_equal "test/fixtures/plugins:plugins/files:/src/htmseek-obsidian", PluginSets.folders("obsidian", from: "/src/htmseek-obsidian", registry:, root:)
      assert_equal "test/fixtures/plugins:/src/htmseek-files", PluginSets.folders("files", from: "/src/htmseek-files", registry:, root:)
    end
  end

  test "a source that is a gem brings its own tests in its folder, and one of plugins/ has them in the application" do
    gems = { "htmseek-web" => Pathname("/gems/htmseek-web-abc"), "htmseek-files" => Pathname("/gems/htmseek-files-1") }

    checkout do |root|
      assert_equal Pathname("/gems/htmseek-web-abc"), PluginSets.home("web", root:, gems:)
      assert_nil PluginSets.home("files", root:, gems:), "the folder of plugins/ is what is loaded"
      assert_nil PluginSets.home("obsidian", root:, gems:), "it is nowhere"
      assert_equal Pathname("/src/htmseek-web"), PluginSets.home("web", from: "/src/htmseek-web", root:, gems:)
      assert_equal Pathname(root).join("../htmseek-web").expand_path, PluginSets.home("web", from: "../htmseek-web", root:, gems:)
    end
  end

  test "the tests that a gem brings are those of its folder test, from the root of the disk" do
    Dir.mktmpdir do |home|
      %w[test/a_test.rb test/deep/b_test.rb test/web_case.rb lib/c_test.rb].each { FileUtils.mkdir_p(File.join(home, File.dirname(it))) && FileUtils.touch(File.join(home, it)) }

      assert_equal [ "#{home}/test/a_test.rb", "#{home}/test/deep/b_test.rb" ], PluginSets.brought(home)
      assert_equal [ "#{home}/test/a_test.rb", "#{home}/test/deep/b_test.rb" ], PluginSets.own("web", root: home, home:), "after those of the application, of which there are none here"
    end
    assert_empty PluginSets.brought(nil)
  end

  test "what a gem brings for HTMseek with it installed takes the place of the application's own, and is not run twice" do
    checkout do |root|
      home = File.join(root, "gem")
      %W[#{root}/test/plugins/installed/web/old_test.rb #{home}/test/a_test.rb].each { FileUtils.mkdir_p(File.dirname(it)) && FileUtils.touch(it) }

      assert_equal [ "test/plugins/installed/web/old_test.rb", "#{home}/test/a_test.rb" ], PluginSets.own("web", root:, home:)
      assert_equal [ "test/plugins/installed/web/old_test.rb" ], PluginSets.as_installed("web", root:, home:)

      FileUtils.mkdir_p(File.join(home, "test/installed")) && FileUtils.touch(File.join(home, "test/installed/new_test.rb"))

      assert_equal [ "#{home}/test/a_test.rb", "#{home}/test/installed/new_test.rb" ], PluginSets.own("web", root:, home:)
      assert_equal [ "#{home}/test/installed/new_test.rb" ], PluginSets.as_installed("web", root:, home:)
    end
    assert_empty PluginSets.with_htmseek(nil)
  end

  test "a folder is a plugin by its entry file, and is known by its short name" do
    Dir.mktmpdir do |folder|
      assert_nil PluginSets.named(folder)
      FileUtils.mkdir_p(File.join(folder, "lib")) && FileUtils.touch(File.join(folder, "lib/htmseek-shed.rb"))

      assert_equal "shed", PluginSets.named(folder)
    end
  end

  # A gemspec, as far as it is asked
  Spec = Struct.new(:name, :needs) do
    def runtime_dependencies = needs.map { Gem::Dependency.new(it) }
  end

  test "what the plugin of a folder needs is what its gemspec depends on, and what that depends on before it" do
    specs = { "htmseek-biomedical" => Spec.new("htmseek-biomedical", %w[htmseek-terms rails]), "htmseek-terms" => Spec.new("htmseek-terms", []) }

    assert_equal %w[htmseek-terms htmseek-biomedical], PluginSets.needed(Spec.new("htmseek-pubmed", %w[nokogiri htmseek-biomedical htmseek-terms]), specs:)
    assert_empty PluginSets.needed(Spec.new("htmseek-web", %w[nokogiri]), specs:)
    assert_empty PluginSets.needed(nil, specs:), "a folder without a gemspec"
    assert_equal %w[htmseek-absent], PluginSets.needed(Spec.new("htmseek-x", %w[htmseek-absent]), specs:), "named all the same: the run then says that it is not installed"
  end

  test "the plugin of a folder runs beside the made-up ones and the gems that its gemspec depends on" do
    Dir.mktmpdir do |folder|
      File.write(File.join(folder, "htmseek-shed.gemspec"), %(Gem::Specification.new { |s| s.name = "htmseek-shed"; s.version = "0.1.0"; s.summary = "x"; s.authors = [ "x" ]; s.add_dependency "htmseek-tools" }))

      assert_equal "test/fixtures/plugins:htmseek-tools:#{folder}", PluginSets.beside(folder, specs: {})
    end
    Dir.mktmpdir { |folder| assert_equal "test/fixtures/plugins:#{folder}", PluginSets.beside(folder) }
  end

  test "a run finds the application's library by its name before anything is loaded" do
    assert_equal "/app/lib", PluginSets.library(root: "/app", before: nil)
    assert_equal "/app/lib:/else", PluginSets.library(root: "/app", before: "/else")
  end

  test "what a needed plugin needs is in the set too, before it" do
    assert_equal %w[terms biomedical pubmed], PluginSets.plugins("pubmed", registry:)
  end

  test "a set that is not known is said so, with those that are" do
    error = assert_raises(PluginSets::Unknown) { PluginSets.folders("authors", registry:) }
    assert_match(/no set "authors".*pubmed, web, files, obsidian/, error.message)
  end

  test "a source that is not installed where the sets are asked for has no set: what it needs is not known" do
    error = assert_raises(PluginSets::Unknown) { PluginSets.plugins("web", registry: Htmseek::Registry.new) }
    assert_match(/htmseek-web is not installed here.*without HTMSEEK_PLUGINS/, error.message)
  end

  test "every set has tests of its own: in the application for a folder of plugins/, in its folder for a gem" do
    PluginSets::SOURCES.each do |source|
      home = PluginSets.home(source, root: Rails.root)
      own  = PluginSets.own(source, root: Rails.root, home:)

      assert_path_exists (home || Rails.root.join("plugins", source)).join("lib", "htmseek-#{source}.rb")
      assert_not_empty own.grep_v(%r{\Atest/plugins/installed/}), source
      assert own.all? { it.start_with?("test/plugins/#{source}/", "test/plugins/installed/#{source}/", "#{home}/test/") }
    end
  end

  test "a set of a gem that brought no tests of its own is not run, though the application has tests with it installed" do
    Dir.mktmpdir do |gem|
      installed = [ "test/plugins/installed/web/reading_test.rb" ]

      assert_equal "The set web has no tests of its own: its gem in #{gem} brought none in test/ (its gemspec may leave them out). Nothing was run.",
                   PluginSets.empty("web", own: installed, home: gem)
      FileUtils.mkdir_p(File.join(gem, "test"))
      File.write(File.join(gem, "test/address_test.rb"), "")
      assert_nil PluginSets.empty("web", own: installed + PluginSets.brought(gem), home: gem)
    end
    assert_nil PluginSets.empty("files", own: [ "test/plugins/files/reader_test.rb" ], home: nil), "a folder of plugins/ has its own in the application"
    assert_equal "The set files has no tests of its own, neither in test/plugins nor in its gem: nothing was run.", PluginSets.empty("files", own: [], home: nil)
  end

  test "the line of the plugins that are gems counts each, and says so when there is none" do
    ended = [ [ "web", "passed, 135 runs, 481 assertions, 0 failures, 0 errors, 0 skips" ], [ "files", "FAILED, 9 runs, 9 assertions, 1 failures, 0 errors, 0 skips" ] ]

    assert_equal "Plugin gems: web passed, 135 runs, 481 assertions, 0 failures, 0 errors, 0 skips + files FAILED, 9 runs, 9 assertions, 1 failures, 0 errors, 0 skips", PluginSets.gems_line(ended)
    assert_equal "Plugin gems: none is in the bundle, NO TEST WAS RUN", PluginSets.gems_line([])
  end

  test "the tests of the core are all but those of the real plugins" do
    Dir.mktmpdir do |root|
      %w[test/models/a_test.rb test/plugins/web/b_test.rb test/plugins/c_test.rb test/support/d_test.rb test/support/d.rb
         test/plugins/installed/web/e_test.rb test/plugins/installed/files/f_test.rb].each do
        FileUtils.mkdir_p(File.join(root, File.dirname(it)))
        FileUtils.touch(File.join(root, it))
      end

      assert_equal %w[test/models/a_test.rb test/support/d_test.rb], PluginSets.core(root:)
      assert_equal %w[test/plugins/installed/web/e_test.rb test/plugins/web/b_test.rb], PluginSets.own("web", root:)
      assert_equal %w[test/plugins/installed/files/f_test.rb], PluginSets.own("files", root:)
      assert_empty PluginSets.own("obsidian", root:)
    end
  end

  test "a set passes when tests ran, none failed and the run ended well" do
    assert PluginSets.passed?(GOOD, true)
    assert_not PluginSets.passed?(GOOD, false), "the process failed"
    assert_not PluginSets.passed?(GOOD.sub("0 failures", "2 failures"), true)
    assert_not PluginSets.passed?(GOOD.sub("0 errors", "1 errors"), true)
  end

  test "a run of no test is a failure, and so is one that counts nothing" do
    assert_not PluginSets.passed?("0 runs, 0 assertions, 0 failures, 0 errors, 0 skips", true)
    assert_not PluginSets.passed?("", true)
    assert_match(/\ASet web \(web\): FAILED, NO TEST WAS RUN: 0 runs/, PluginSets.line("web", "0 runs, 0 assertions, 0 failures, 0 errors, 0 skips", true, registry:))
    assert_equal "Set web (web): FAILED, no test was run", PluginSets.line("web", "it could not load", false, registry:)
    assert_equal "FAILED, no test was run", PluginSets.ended("it could not load", false)
    assert_equal "passed, 12 runs, 40 assertions, 0 failures, 0 errors, 1 skips", PluginSets.ended(GOOD, true)
  end

  test "the line of a set says which plugins it had and what the run counted last" do
    twice = "3 runs, 3 assertions, 0 failures, 0 errors, 0 skips\n#{GOOD}"

    assert_equal "Set obsidian (files + obsidian): passed, 12 runs, 40 assertions, 0 failures, 0 errors, 1 skips", PluginSets.line("obsidian", twice, true, registry:)
    assert_match(/\ASet pubmed \(terms \+ biomedical \+ pubmed\): FAILED, 12 runs/, PluginSets.line("pubmed", GOOD, false, registry:))
  end

  test "the application's tests of a plugin as it is installed are those of its folder there, and of no other plugin" do
    Dir.mktmpdir do |root|
      %w[installed/biomedical/pages_test.rb installed/biomedical/deep/more_test.rb installed/biomedical/support.rb installed/pubmed/reading_test.rb biomedical/old_test.rb]
        .each { FileUtils.mkdir_p(File.join(root, "test/plugins", File.dirname(it))) && FileUtils.touch(File.join(root, "test/plugins", it)) }

      assert_equal %w[test/plugins/installed/biomedical/deep/more_test.rb test/plugins/installed/biomedical/pages_test.rb], PluginSets.installed("biomedical", root:)
      assert_empty PluginSets.installed("authors", root:)
    end
    assert_not_empty PluginSets.installed("biomedical", root: Rails.root)
  end

  test "the rules for a plugin's files are every test that reads the plugins wherever they are" do
    reading = Dir.glob("test/**/*_test.rb", base: Rails.root).select { Rails.root.join(it).read.include?(%(require "support/plugin_) + %(code")) } # in two parts: this file is none of them

    assert_equal reading.sort, PluginSets::RULES.sort, "a rule that is not listed is not run with a plugin from a folder"
    assert_equal PluginSets::RULES, PluginSets.rules(root: Rails.root)
    Dir.mktmpdir { |root| assert_empty PluginSets.rules(root:) }
  end

  test "they run with all that the whole suite has, and the plugin from its folder" do
    assert_equal "plugins:test/fixtures/plugins:/src/htmseek-biomedical", PluginSets.among("/src/htmseek-biomedical")
  end
end
