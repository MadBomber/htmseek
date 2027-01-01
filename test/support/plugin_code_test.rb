# frozen_string_literal: true

require "minitest/autorun"
require "pathname"
require "tmpdir"
require_relative "../../lib/htmseek/plugins"
require_relative "plugin_code"

class PluginCodeTest < Minitest::Test
  # A checkout with one plugin in plugins/ and a made-up one of the tests, and a gem and a checkout of it elsewhere
  def with_places
    Dir.mktmpdir do |base|
      base = Pathname(base).realpath
      root, gem, checkout = base.join("app"), base.join("gems/htmseek-web-0a1b2c3d"), base.join("src/htmseek-web")
      { root.join("plugins/shed/public/plugins/shed/tools.js") => "shed", root.join("plugins/README.md") => "", root.join("test/fixtures/plugins/web/lib/htmseek-web.rb") => "",
        gem.join("public/plugins/web/site.js") => "gem", gem.join("lib/htmseek/web.rb") => "", checkout.join("public/plugins/web/site.js") => "checkout" }.each do |file, text|
        file.dirname.mkpath
        file.write(text)
      end
      yield root, gem, checkout
    end
  end

  def test_a_plugin_is_read_from_plugins_and_from_the_gem_whatever_its_revision_is_called
    with_places do |root, gem, _|
      assert_equal({ "plugins/shed" => root.join("plugins/shed"), "htmseek-web" => gem }, PluginCode.folders(gems: { "htmseek-web" => gem }, homes: {}, root:))
      assert_equal({ "plugins/shed/public/plugins/shed/tools.js" => "shed", "htmseek-web/public/plugins/web/site.js" => "gem" },
                   PluginCode.files("public/**/*.js", gems: { "htmseek-web" => gem }, homes: { "web" => gem }, root:).transform_values(&:read))
    end
  end

  def test_a_checkout_that_stands_in_for_the_gem_is_read_and_a_made_up_plugin_of_the_same_name_is_not
    with_places do |root, gem, checkout|
      read = ->(home) { PluginCode.files("public/**/*.js", gems: { "htmseek-web" => gem }, homes: { "web" => home }, root:)["htmseek-web/public/plugins/web/site.js"].read }

      assert_equal "checkout", read.call(checkout)
      assert_equal "gem", read.call(root.join("test/fixtures/plugins/web"))
    end
  end

  def test_every_folder_is_read_but_the_tests
    with_places do |root, gem, _|
      { "assets/more.mjs" => "", "db/seed.rb" => "", "test/made_up.rb" => "", "lib/htmseek/test/part.rb" => "" }.each { |file, text| gem.join(file).tap { it.dirname.mkpath }.write(text) }
      root.join("plugins/shed/test").mkpath
      root.join("plugins/shed/test/made_up.rb").write("")

      assert_equal %w[htmseek-web/assets/more.mjs htmseek-web/db/seed.rb htmseek-web/lib/htmseek/test/part.rb htmseek-web/lib/htmseek/web.rb],
                   PluginCode.files("**/*.{rb,mjs}", gems: { "htmseek-web" => gem }, homes: {}, root:).keys
    end
  end

  def test_a_plugin_that_is_loaded_from_a_folder_and_is_no_gem_of_the_bundle_is_read_too
    with_places do |root, gem, checkout|
      homes = { "web" => checkout, "shelf" => root.join("test/fixtures/plugins/shelf") }

      assert_equal({ "plugins/shed" => root.join("plugins/shed"), "htmseek-web" => checkout }, PluginCode.folders(gems: {}, homes:, root:))
      assert_equal gem, PluginCode.folders(gems: { "htmseek-web" => gem }, homes: homes.except("web"), root:)["htmseek-web"]
    end
  end

  def test_with_nothing_in_plugins_and_no_gem_there_is_nothing_to_read
    with_places do |root, _, _|
      root.join("plugins/shed").rmtree

      assert_empty PluginCode.files("**/*", gems: {}, homes: {}, root:)
    end
  end
end
