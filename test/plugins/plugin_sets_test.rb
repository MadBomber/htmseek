require "test_helper"
require "support/plugin_sets"

# The sets that htmseek:test:sources runs, as the real plugins declare them. Here all of them are installed
class RealPluginSetsTest < ActiveSupport::TestCase
  test "each source is alone with the plugins it declares that it needs" do
    sets = PluginSets::SOURCES.to_h { [ it, PluginSets.plugins(it) ] }

    assert_equal({ "pubmed" => %w[biomedical pubmed], "web" => %w[web], "files" => %w[files], "obsidian" => %w[files obsidian] }, sets)
    assert_equal "test/fixtures/plugins:plugins/biomedical:plugins/pubmed", PluginSets.folders("pubmed")
  end

  test "every plugin of a set is a folder of plugins/" do
    PluginSets::SOURCES.flat_map { PluginSets.plugins(it) }.each { assert_path_exists Rails.root.join("plugins", it, "lib", "htmseek-#{it}.rb") }
  end

  test "every real source has a set" do
    real = Htmseek.registry.plugins.select { it.sources.any? && Rails.root.join("plugins", it.name).directory? }

    assert_equal PluginSets::SOURCES.sort, real.map(&:name).sort
  end
end
