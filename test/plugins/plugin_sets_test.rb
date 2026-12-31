require "test_helper"
require "support/plugin_sets"

# The sets that htmseek:test:sources runs, as the real plugins declare them. Here all of them are installed
class RealPluginSetsTest < ActiveSupport::TestCase
  test "each source is alone with the plugins it declares that it needs" do
    sets = PluginSets::SOURCES.to_h { [ it, PluginSets.plugins(it) ] }

    assert_equal({ "pubmed" => %w[biomedical pubmed], "web" => %w[web], "files" => %w[files], "obsidian" => %w[files obsidian] }, sets)
    assert_equal "test/fixtures/plugins:plugins/biomedical:plugins/pubmed", PluginSets.folders("pubmed")
    assert_equal "test/fixtures/plugins:htmseek-web", PluginSets.folders("web"), "a gem is named by its name"
  end

  test "a source that is a gem and needs a gem is in a set with it, both by their names" do
    assert_equal "test/fixtures/plugins:htmseek-files", PluginSets.folders("files")
    assert_equal "test/fixtures/plugins:htmseek-files:htmseek-obsidian", PluginSets.folders("obsidian")
    assert_equal %w[htmseek-files], PluginSets.needed(Gem.loaded_specs.fetch("htmseek-obsidian")), "as its gemspec says, for htmseek:test:plugin"
  end

  # The made-up plugins are sources too, and have no set
  def real = Htmseek::Plugins.homes.reject { |_, home| home.to_s.start_with?(Rails.root.join(PluginSets::FAKES).to_s) }

  test "every plugin of a set is installed: a folder of plugins/, or a gem of the bundle" do
    assert_empty PluginSets::SOURCES.flat_map { PluginSets.plugins(it) }.uniq - real.keys
    assert_equal Htmseek::Plugins.gems["htmseek-web"], real["web"]
  end

  test "every real source has a set" do
    sources = Htmseek.registry.plugins.select { it.sources.any? && real.key?(it.name) }

    assert_equal PluginSets::SOURCES.sort, sources.map(&:name).sort
  end
end
