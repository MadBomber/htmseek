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

  test "a set is the made-up plugins and one source, with what the source declares that it needs" do
    assert_equal "test/fixtures/plugins:plugins/web", PluginSets.folders("web", registry:)
    assert_equal "test/fixtures/plugins:plugins/files:plugins/obsidian", PluginSets.folders(:obsidian, registry:)
    assert_equal %w[files obsidian], PluginSets.plugins("obsidian", registry:)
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

  test "every set has tests of its own" do
    PluginSets::SOURCES.each do |source|
      assert_path_exists Rails.root.join("plugins", source, "lib", "htmseek-#{source}.rb")
      assert_not_empty PluginSets.own(source, root: Rails.root), source
      assert PluginSets.own(source, root: Rails.root).all? { it.start_with?("test/plugins/#{source}/", "test/plugins/installed/#{source}/") }
    end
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
  end

  test "the line of a set says which plugins it had and what the run counted last" do
    twice = "3 runs, 3 assertions, 0 failures, 0 errors, 0 skips\n#{GOOD}"

    assert_equal "Set obsidian (files + obsidian): passed, 12 runs, 40 assertions, 0 failures, 0 errors, 1 skips", PluginSets.line("obsidian", twice, true, registry:)
    assert_match(/\ASet pubmed \(terms \+ biomedical \+ pubmed\): FAILED, 12 runs/, PluginSets.line("pubmed", GOOD, false, registry:))
  end
end
