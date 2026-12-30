# frozen_string_literal: true

require "open3"
require "rbconfig"
require_relative "plugin_helper"

class PluginsTest < Minitest::Test
  Plugins = Htmseek::Plugins

  def test_folders_are_a_list_from_the_root_of_the_application
    assert_equal [ Pathname("/app/plugins"), Pathname("/else/where") ], Plugins.paths([ "plugins", "/else/where" ].join(File::PATH_SEPARATOR), root: "/app")
    assert_equal [ Plugins::APP_ROOT.join("plugins") ], Plugins.paths("plugins")
  end

  def test_empty_means_no_plugins
    assert_empty Plugins.paths("")
    assert_empty Plugins.entries([])
  end

  def test_a_folder_is_where_it_really_is_behind_every_link
    Dir.mktmpdir do |base|
      real = Pathname(base).realpath.join("real").tap(&:mkpath)
      link = Pathname(base).join("link").tap { it.make_symlink(real) }

      assert_equal [ real, real, real.join("lib") ], [ link, link.to_s, link.join("lib/../lib").tap { real.join("lib").mkpath } ].map { Plugins.real(it) }
      assert_equal real, Dir.chdir(base) { Plugins.real("link") }
    end
  end

  def test_a_folder_that_is_not_there_is_as_it_was_named
    Dir.mktmpdir do |base|
      dangling = Pathname(base).join("dangling").tap { it.make_symlink("/nowhere/at/all") }

      assert_equal [ Pathname("/nowhere/plugins"), dangling ], [ "/nowhere/else/../plugins", dangling ].map { Plugins.real(it) }
    end
  end

  def test_entries_are_sorted_and_a_missing_folder_has_none
    entries = Plugins.entries([ Pathname("/nowhere"), PluginFixtures::FOLDER ])

    assert_equal %w[htmseek-garden.rb htmseek-shelf.rb htmseek-ward.rb], entries.map { it.basename.to_s }
  end

  def test_the_folder_of_one_plugin_is_a_set_of_that_one
    entries = Plugins.entries([ PluginFixtures::FOLDER.join("shelf"), PluginFixtures::FOLDER.join("ward") ])

    assert_equal %w[shelf/lib/htmseek-shelf.rb ward/lib/htmseek-ward.rb], entries.map { it.relative_path_from(PluginFixtures::FOLDER).to_s }
    assert_equal 3, Plugins.entries([ PluginFixtures::FOLDER, PluginFixtures::FOLDER.join("shelf") ]).size, "named twice, it is one"
  end

  def test_loading_twice_registers_once
    before = Htmseek.registry.plugins.size
    Plugins.load([ PluginFixtures::FOLDER ])

    assert_equal before, Htmseek.registry.plugins.size
  end

  def test_a_plugin_can_require_parts_of_htmseek_by_name
    assert_includes $LOAD_PATH, Plugins::APP_ROOT.join("lib").to_s
  end

  def test_a_plugin_can_require_the_library_of_another_by_name_as_it_will_when_both_are_gems
    assert_includes $LOAD_PATH, PluginFixtures::FOLDER.join("shelf/lib").to_s
    assert_equal 1, $LOAD_PATH.count(PluginFixtures::FOLDER.join("shelf/lib").to_s)
  end

  def test_a_plugin_that_requires_the_library_of_one_that_is_not_installed_is_refused_with_both_names
    with_entry("needy", %(require "htmseek/absent_one")) do |folder|
      error = assert_raises(Htmseek::PluginError) { Plugins.load([ folder ]) }

      assert_equal Plugins.lacking("htmseek-needy", "absent_one"), error.message
    end
  end

  def test_any_other_library_that_cannot_be_loaded_is_said_as_ruby_says_it
    with_entry("broken", %(require "htmseek/absent_one/part")) { |folder| assert_raises(LoadError) { Plugins.load([ folder ]) } }
    with_entry("lonely", %(require "no_library_of_this_name")) { |folder| assert_raises(LoadError) { Plugins.load([ folder ]) } }
  end

  def test_what_a_plugin_lacks_names_both_and_says_what_to_install
    assert_equal "htmseek-a needs the plugin b, which is not installed. Install htmseek-b where HTMSEEK_PLUGINS looks (plugins/ unless it is set), or take htmseek-a out.",
                 Plugins.lacking("htmseek-a", "b")
  end

  # @yield [Pathname] a folder with one plugin, whose entry file is that code
  def with_entry(name, code)
    Dir.mktmpdir do |base|
      folder = Pathname(base).realpath
      folder.join(name, "lib").mkpath
      folder.join(name, "lib", "htmseek-#{name}.rb").write(code)
      yield folder
    ensure
      $LOAD_PATH.delete(folder.join(name, "lib").to_s)
    end
  end

  # In a process of its own, as this one may have Rails and the database
  def test_the_api_loads_without_rails_and_without_htm
    code = %(require "./lib/htmseek/plugin_api"; Htmseek::Plugins.load(Htmseek::Plugins.paths("test/fixtures/plugins")); ) +
           %(print Htmseek.registry.check!.plugins.size, defined?(Rails).inspect, defined?(HTM).inspect, defined?(Sequel).inspect)
    output, = Open3.capture2e({ "RUBYOPT" => nil }, RbConfig.ruby, "-e", code, chdir: Plugins::APP_ROOT.to_s)

    assert_equal "4nilnilnil", output
  end
end
