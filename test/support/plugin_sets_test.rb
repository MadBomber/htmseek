require "test_helper"
require_relative "plugin_sets"
require "tmpdir"

class PluginSetsTest < ActiveSupport::TestCase
  GOOD = "Running 12 tests\n....\n12 runs, 40 assertions, 0 failures, 0 errors, 1 skips\n".freeze

  test "a set is the made-up plugins and one source, with what the source needs" do
    assert_equal "test/fixtures/plugins:plugins/web", PluginSets.folders("web")
    assert_equal "test/fixtures/plugins:plugins/files:plugins/obsidian", PluginSets.folders(:obsidian)
    assert_equal %w[files obsidian], PluginSets.plugins("obsidian")
  end

  test "a set that is not known is said so, with those that are" do
    error = assert_raises(PluginSets::Unknown) { PluginSets.folders("authors") }
    assert_match(/no set "authors".*pubmed, web, files, obsidian/, error.message)
  end

  test "every set names plugins that are there, and has tests of its own" do
    PluginSets::SOURCES.each_key do |source|
      PluginSets.plugins(source).each { assert_path_exists Rails.root.join("plugins", it, "lib", "htmseek-#{it}.rb") }
      assert_not_empty PluginSets.own(source, root: Rails.root), source
      assert PluginSets.own(source, root: Rails.root).all? { it.start_with?("test/plugins/#{source}/") }
    end
  end

  test "the tests of the core are all but those of the real plugins" do
    Dir.mktmpdir do |root|
      %w[test/models/a_test.rb test/plugins/web/b_test.rb test/plugins/c_test.rb test/support/d_test.rb test/support/d.rb].each do
        FileUtils.mkdir_p(File.join(root, File.dirname(it)))
        FileUtils.touch(File.join(root, it))
      end

      assert_equal %w[test/models/a_test.rb test/support/d_test.rb], PluginSets.core(root:)
      assert_equal %w[test/plugins/web/b_test.rb], PluginSets.own("web", root:)
      assert_empty PluginSets.own("files", root:)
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
    assert_match(/\ASet web \(web\): FAILED, NO TEST WAS RUN: 0 runs/, PluginSets.line("web", "0 runs, 0 assertions, 0 failures, 0 errors, 0 skips", true))
    assert_equal "Set web (web): FAILED, no test was run", PluginSets.line("web", "it could not load", false)
  end

  test "the line of a set says which plugins it had and what the run counted last" do
    twice = "3 runs, 3 assertions, 0 failures, 0 errors, 0 skips\n#{GOOD}"

    assert_equal "Set obsidian (files + obsidian): passed, 12 runs, 40 assertions, 0 failures, 0 errors, 1 skips", PluginSets.line("obsidian", twice, true)
    assert_match(/\ASet pubmed \(pubmed\): FAILED, 12 runs/, PluginSets.line("pubmed", GOOD, false))
  end
end
