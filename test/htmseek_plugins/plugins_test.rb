# frozen_string_literal: true

require "open3"
require "rbconfig"
require_relative "plugin_helper"

class PluginsTest < Minitest::Test
  Plugins = Htmseek::Plugins

  # A bundle with two plugins, as Bundler would have it, and an application with a folder plugins/ and one elsewhere
  Spec   = Struct.new(:name, :full_gem_path)
  BUNDLE = { "htmseek-files" => Pathname("/gems/htmseek-files-1"), "htmseek-web" => Pathname("/gems/htmseek-web-abc") }.freeze

  # @yield [Pathname, Pathname] the root of an application with plugins/ in it, and a folder elsewhere
  def with_application
    Dir.mktmpdir do |base|
      root = Pathname(base).realpath
      yield root.join("app").tap { it.join("plugins").mkpath }, root.join("mine").tap(&:mkpath)
    end
  end

  def test_folders_are_a_list_from_the_root_of_the_application
    with_application do |root, mine|
      assert_equal [ root.join("plugins"), mine ], Plugins.paths([ "plugins", mine ].join(File::PATH_SEPARATOR), root:, gems: {})
    end
    assert_equal [ Plugins::APP_ROOT.join("plugins") ], Plugins.paths("plugins", gems: {})
  end

  def test_empty_means_no_plugins
    assert_empty Plugins.paths("")
    assert_empty Plugins.paths("", gems: BUNDLE)
    assert_empty Plugins.entries([])
  end

  def test_the_gems_that_are_plugins_are_known_by_their_names
    specs = [ Spec.new("rails", "/gems/rails"), Spec.new("htmseek-web", "/gems/htmseek-web-abc"), Spec.new("htm", "/gems/htm"),
              Spec.new("htmseek-files", "/gems/htmseek-files-1"), Spec.new("htmseek", "/gems/htmseek"), Spec.new("not-htmseek-web", "/gems/x") ]

    assert_equal BUNDLE, Plugins.gems(specs)
    assert_equal %w[htmseek-files htmseek-web], Plugins.gems(specs).keys, "sorted"
    assert_empty Plugins.gems([])
  end

  def test_without_a_word_the_plugins_are_all_that_comes_with_htmseek
    before = ENV.delete("HTMSEEK_PLUGINS")

    assert_equal %w[plugins], Plugins.words
    assert_equal [ Plugins::APP_ROOT.join("plugins"), *BUNDLE.values ], Plugins.paths(gems: BUNDLE)
  ensure
    ENV["HTMSEEK_PLUGINS"] = before if before
  end

  # What an installation had set while all plugins were folders: the old guide's own example
  def test_the_word_plugins_stands_for_the_folder_and_every_gem_that_is_a_plugin_so_an_old_value_means_what_it_meant
    with_application do |root, mine|
      assert_equal [ root.join("plugins"), *BUNDLE.values, mine ], Plugins.paths("plugins:#{mine}", root:, gems: BUNDLE)
      assert_equal [ root.join("plugins") ], Plugins.paths(root.join("plugins").to_s, root:, gems: BUNDLE), "the folder by its path is the folder alone"
      assert_equal [ root.join("plugins") ], Plugins.paths("./plugins", root:, gems: BUNDLE)
    end
  end

  def test_a_gem_is_named_by_its_name_and_then_it_is_that_gem_alone
    with_application do |root, mine|
      assert_equal [ Pathname("/gems/htmseek-web-abc"), mine ], Plugins.paths("htmseek-web:#{mine}", root:, gems: BUNDLE)
    end
  end

  def test_a_word_that_is_neither_a_folder_that_is_there_nor_a_gem_of_the_bundle_stops_the_start
    with_application do |root, mine|
      error = assert_raises(Htmseek::PluginError) { Plugins.paths("plugins:htmseek-webb:#{mine}:/nowhere/at/all", root:, gems: BUNDLE) }

      assert_equal "HTMSEEK_PLUGINS names htmseek-webb, /nowhere/at/all, which is neither a folder that is there nor a gem of the bundle: " \
                   "the gems of the bundle that are plugins are htmseek-files, htmseek-web. Nothing was started.", error.message
      error = assert_raises(Htmseek::PluginError) { Plugins.paths("plugins:htmseek-web", root:, gems: {}) }
      assert_match(/names htmseek-web, .* no plugin is a gem of the bundle \(BUNDLE_WITHOUT may leave the group plugins out\)/, error.message)
      assert_equal [ root.join("plugins") ], Plugins.paths("plugins", root: root, gems: {}), "plugins itself need not be there, and is none of the gems"
      assert_equal [ root.join("gone/plugins") ], Plugins.paths("plugins", root: root.join("gone"), gems: {})
    end
  end

  def test_a_plugin_is_left_out_by_its_name_with_a_minus
    assert_equal %w[web files], Plugins.without("plugins:-web:-htmseek-files:/else")
    assert_empty Plugins.without("plugins:htmseek-web")
    with_application { |root, _| assert_equal [ root.join("plugins"), *BUNDLE.values ], Plugins.paths("plugins:-web", root:, gems: BUNDLE) }
    assert_equal %w[htmseek-garden.rb htmseek-ward.rb], Plugins.entries([ PluginFixtures::FOLDER ], without: %w[shelf]).map { it.basename.to_s }
  end

  def test_leaving_out_a_plugin_that_is_not_there_stops_the_start
    error = assert_raises(Htmseek::PluginError) { Plugins.load([ PluginFixtures::FOLDER ], without: %w[shelff ward]) }

    assert_equal "HTMSEEK_PLUGINS leaves out shelff, and there is no such plugin: there are garden, shelf, ward. Nothing was started.", error.message
    assert_nil Plugins.nobody(%w[ward], [ PluginFixtures::FOLDER ])
  end

  # @yield [Hash{String => Pathname}] two plugins, each in a folder of the given name below a folder of its own
  def with_plugins_in(*folders)
    Dir.mktmpdir do |base|
      yield %w[zebra apple].zip(folders).to_h { |name, folder|
        home = Pathname(base).realpath.join(folder, "htmseek-#{name}-1")
        home.join("lib").mkpath
        home.join("lib/htmseek-#{name}.rb").write(%(Htmseek.register("htmseek-#{name}", title: "#{name}") { |plugin| plugin.facets Htmseek::Facet.new(key: "#{name}", label: "#{name}", type: :text) }))
        [ "htmseek-#{name}", home ]
      }
    end
  end

  # Bundler installs a gem where it likes: below the Ruby, below vendor/bundle, below a path of its own
  def test_the_order_of_loading_is_that_of_the_names_wherever_the_plugins_are_installed
    orders = [ %w[a z], %w[z a] ].map do |folders|
      with_plugins_in(*folders) do |gems|
        entries  = Plugins.entries(gems.values, gems:)
        registry = Htmseek::Registry.new
        entries.each { |entry| registry.instance_eval(entry.read.sub("Htmseek.register", "register")) }
        [ entries.map { Plugins.short(it) }, registry.plugins.map(&:name), registry.digest ]
      end
    end

    assert_equal [ %w[apple zebra], %w[apple zebra] ], orders.first.first(2)
    assert_equal orders.first, orders.last, "the same order and the same digest from other folders"
  end

  def test_of_two_plugins_with_one_name_the_folder_is_taken_and_the_gem_of_the_bundle_is_not
    with_plugins_in("gems", "gems") do |gems|
      checkout = gems["htmseek-apple"].join("../../mine/apple").tap { it.join("lib").mkpath }
      checkout.join("lib/htmseek-apple.rb").write("")

      assert_equal [ checkout.join("lib/htmseek-apple.rb").cleanpath, gems["htmseek-zebra"].join("lib/htmseek-zebra.rb") ],
                   Plugins.entries([ *gems.values, checkout.cleanpath ], gems:)
      assert_equal 3, Plugins.entries([ *gems.values, checkout.cleanpath ], gems: {}).size, "two folders with one name are both found: the registry refuses the second"
    end
  end

  def test_a_gem_that_is_installed_and_not_loaded_is_named_with_the_reason
    gems  = BUNDLE
    files = [ Pathname("/gems/htmseek-files-1/lib/htmseek-files.rb") ]

    assert_empty Plugins.idle(gems.values.map { it.join("lib", "#{it.basename.to_s[/htmseek-[a-z]+/]}.rb") }, gems:, without: [], declared: [])
    assert_equal({ "web" => "htmseek-web is installed and not loaded: HTMSEEK_PLUGINS names other plugins and neither htmseek-web nor plugins, which stands for all that comes with HTMseek. Its sources are not read." },
                 Plugins.idle(files, gems:, without: [], declared: []))
    assert_equal({ "web" => "htmseek-web is installed and not loaded: HTMSEEK_PLUGINS leaves it out (-web). Its sources are not read." }, Plugins.idle(files, gems:, without: %w[web], declared: []))
    assert_empty Plugins.idle([ Pathname("/src/htmseek-web/lib/htmseek-web.rb"), *files ], gems:, without: [], declared: []), "a checkout of it is loaded in its place"
  end

  def test_a_folder_of_plugins_that_is_loaded_in_the_place_of_a_gem_is_named
    with_application do |root, mine|
      left, meant = root.join("plugins/web/lib/htmseek-web.rb"), mine.join("htmseek-files/lib/htmseek-files.rb")
      [ left, meant ].each { it.dirname.mkpath && it.write("") }
      own = root.join("plugins/shed/lib/htmseek-shed.rb")

      assert_equal({ "web" => "plugins/web is loaded, and not the gem htmseek-web of the bundle. Delete that folder if it was left over." }, Plugins.hiding([ left, meant, own ], gems: BUNDLE, root:))
      assert_empty Plugins.hiding([ left ], gems: {}, root:)
    end
  end

  Dependency = Struct.new(:name)

  def test_the_plugins_that_the_gemfile_names_are_known_also_when_bundler_left_their_group_out
    assert_equal %w[htmseek-files htmseek-web], Plugins.declared(%w[rails htmseek-web htm htmseek-files].map { Dependency.new(it) })
    assert_empty Plugins.declared([])
    assert_includes Plugins.declared, "htmseek-web", "of this bundle"
  end

  def test_a_plugin_of_the_gemfile_that_bundler_left_out_is_named_with_the_reason
    said = Plugins.idle([], gems: {}, without: [], declared: %w[htmseek-web])

    assert_equal({ "web" => "htmseek-web is in the Gemfile and not in the bundle: Bundler was told to leave its group out (BUNDLE_WITHOUT). Its sources are not read." }, said)
    assert_empty Plugins.idle([ Pathname("/gems/htmseek-web-abc/lib/htmseek-web.rb") ], gems: BUNDLE.slice("htmseek-web"), without: [], declared: %w[htmseek-web])
  end

  def test_the_folder_of_a_plugin_is_found_by_its_short_and_by_its_full_name
    paths = [ PluginFixtures::FOLDER ]

    assert_equal %w[garden shelf ward], Plugins.homes(paths, without: []).keys
    assert_equal PluginFixtures::FOLDER.join("shelf"), Plugins.home("shelf", paths, without: [])
    assert_equal PluginFixtures::FOLDER.join("shelf"), Plugins.home("htmseek-shelf", [ PluginFixtures::FOLDER.join("shelf") ], without: [])
    assert_nil Plugins.home("web", paths, without: [])
    assert_equal %w[web web shelf], [ "web", "htmseek-web", PluginFixtures::FOLDER.join("shelf/lib/htmseek-shelf.rb") ].map { Plugins.short(it) }
  end

  # Bundler has the lib folder of every gem where Ruby looks. Of the plugins, only those that are loaded stay there
  def test_the_library_of_a_gem_that_is_left_out_cannot_be_required
    Dir.mktmpdir do |base|
      gems = %w[htmseek-kept htmseek-left].to_h { [ it, Pathname(base).realpath.join(it).tap { |gem| gem.join("lib").mkpath } ] }
      kept, left = gems.values.map { it.join("lib") }

      assert_equal [ left.to_s ], Plugins.left_out([ kept.join("htmseek-kept.rb") ], gems)
      assert_equal [ kept.to_s, left.to_s ], Plugins.left_out([], gems)
      assert_empty Plugins.left_out(gems.values.map { it.join("lib/x.rb") }, gems)
    end
  end

  def test_a_folder_that_is_named_takes_the_place_of_the_gem_of_its_name
    with_entry("twice", %(require "htmseek/twice/part")) do |folder|
      folder.join("twice/lib/htmseek/twice").mkpath
      folder.join("twice/lib/htmseek/twice/part.rb").write("TWICE_FROM = :folder")
      gem = folder.join("gem/htmseek-twice").tap { it.join("lib/htmseek/twice").mkpath }
      gem.join("lib/htmseek/twice/part.rb").write("TWICE_FROM = :gem")
      gem.join("lib/htmseek-twice.rb").write(%(raise "the gem was entered"))
      $LOAD_PATH.unshift(gem.join("lib").to_s)

      Plugins.load([ gem, folder.join("twice") ], gems: { "htmseek-twice" => gem })

      assert_equal :folder, TWICE_FROM
      refute_includes $LOAD_PATH, gem.join("lib").to_s
    end
  end

  # A second lock kept the old revision of every gem after git pull and bundle install, and said nothing
  def test_the_bundle_has_one_gemfile_and_one_lock
    gemfile = Plugins::APP_ROOT.join("Gemfile").read

    refute_match(/^\s*(lockfile|eval_gemfile)\b/, gemfile)
    refute_match(/Gemfile\.plugins/, gemfile + Plugins::APP_ROOT.join(".gitignore").read)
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

  def test_the_library_of_every_plugin_is_where_ruby_looks_once
    assert_equal 1, $LOAD_PATH.count(PluginFixtures::FOLDER.join("shelf/lib").to_s)
  end

  # The one that borrows is loaded first, by its name: the library is found before its own plugin was entered
  def test_a_plugin_can_require_the_library_of_another_by_name_in_whatever_order_they_load
    with_entry("borrower", %(require "htmseek/lender_of_a_test")) do |folder|
      with_entry("lender", %(require "htmseek/lender_of_a_test")) do |other|
        other.join("lender/lib/htmseek").mkpath
        other.join("lender/lib/htmseek/lender_of_a_test.rb").write("module LenderOfATest; end")

        assert_equal %w[borrower lender], Plugins.load([ folder, other ]).map { Plugins.short(it) }
        assert defined?(::LenderOfATest)
      end
    end
  end

  def test_a_misspelt_part_of_htmseek_is_said_to_be_that_and_no_plugin_that_lacks
    with_entry("sloppy", %(require "htmseek/htpp")) do |folder|
      error = assert_raises(Htmseek::PluginError) { Plugins.load([ folder ]) }

      assert_equal %(htmseek-sloppy requires "htmseek/htpp", which is no part of HTMseek and of no plugin that is installed. Did it mean "htmseek/http"? ) +
                   "If it is the library of a plugin, install htmseek-htpp (docs/managing/plugins.md says how).", error.message
    end
  end

  def test_the_plugins_that_come_with_htmseek_are_not_taken_for_a_misspelt_part_of_it
    assert_empty %w[authors biomedical files obsidian pubmed web garden shelf ward].select { Plugins.meant(it) }
    assert_equal "settings", Plugins.meant("setting")
  end

  def test_a_plugin_with_the_name_of_a_part_of_htmseek_is_refused_before_any_is_entered
    with_entry("http", %(raise "the plugin was entered")) do |folder|
      error = assert_raises(Htmseek::PluginError) { Plugins.load([ folder ]) }

      assert_equal %(htmseek-http has the name of a part of HTMseek: "htmseek/http" is that part, and the plugin's library would never be found. Give the plugin another name. Nothing was started.), error.message
    end
    assert_empty Plugins.namesakes(Plugins.entries(Plugins.paths)), "none of those that are installed"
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
    assert_equal "htmseek-a needs the plugin b, which is not installed. Install htmseek-b (docs/managing/plugins.md says how), or take htmseek-a out.",
                 Plugins.lacking("htmseek-a", "b")
  end

  def test_a_plugin_fits_when_its_first_two_numbers_are_those_of_htmseek
    assert Plugins.fits?("0.4.0", "0.4.0")
    assert Plugins.fits?("0.4.11", "0.4.3"), "the third number is free on both sides"
    assert Plugins.fits?("0.4", "0.4.0")
    assert Plugins.fits?("0.4.0.pre", "0.4.1")
    assert Plugins.fits?("1", "1.0.2"), "a number that is left out is 0"
    refute Plugins.fits?("0.1.0", "0.4.0")
    refute Plugins.fits?("0.5.0", "0.4.9")
    refute Plugins.fits?("1.4.0", "0.4.0")
    refute Plugins.fits?("0.10.0", "0.1.0"), "numbers are compared, not their first digits"
    assert Plugins.fits?("0.10.3", "0.10.0")
  end

  def test_the_plugins_of_the_bundle_have_the_versions_that_bundler_says
    specs = [ Gem::Specification.new("htmseek-web", "0.4.2"), Gem::Specification.new("rails", "8.1.0"), Gem::Specification.new("htmseek-files", "0.4.0") ]

    assert_equal({ "htmseek-files" => "0.4.0", "htmseek-web" => "0.4.2" }, Plugins.versions(specs))
  end

  def test_what_does_not_fit_is_every_gem_of_another_minor_number_and_no_folder
    with_application do |root, mine|
      gems  = %w[htmseek-old htmseek-new htmseek-fine htmseek-unknown].to_h { [ it, root.join("gems", it).tap { |home| home.join("lib").mkpath } ] }
      found = gems.map { |name, home| home.join("lib/#{name}.rb") } + [ mine.join("lib/htmseek-mine.rb") ]
      versions = { "htmseek-old" => "0.3.9", "htmseek-new" => "0.5.0", "htmseek-fine" => "0.4.7", "htmseek-mine" => "0.1.0" }

      assert_equal({ "htmseek-new" => "0.5.0", "htmseek-old" => "0.3.9" }, Plugins.misfits(found, gems:, versions:, ours: "0.4.0"))
      assert_empty Plugins.misfits(found, gems:, versions:, ours: "0.4.0").slice("htmseek-mine"), "a folder is no gem, whatever a gem of its name would be"
      assert_empty Plugins.misfits([], gems:, versions:, ours: "0.4.0"), "what is not loaded is not judged"
    end
  end

  def test_what_is_said_of_an_older_plugin_names_both_versions_and_the_update_of_the_plugin
    assert_equal "htmseek-web is version 0.1.0, older than this HTMseek, 0.4.2: a plugin is made for one HTMseek and has its first two numbers, 0.4. " \
                 "Get the one for this HTMseek with `bundle update htmseek-web`. Nothing was started.",
                 Plugins.misfit("htmseek-web", "0.1.0", "0.4.2")
  end

  def test_what_is_said_of_a_newer_plugin_does_not_advise_to_fetch_the_same_again
    said = Plugins.misfit("htmseek-web", "0.10.0", "0.9.2")

    assert_equal "htmseek-web is version 0.10.0, newer than this HTMseek, 0.9.2: a plugin is made for one HTMseek and has its first two numbers, 0.9. " \
                 "Update HTMseek, or go back to the plugins that came with it: `git checkout Gemfile.lock && bundle install`. Nothing was started.", said
    refute_includes said, "bundle update"
  end

  def test_a_plugin_is_older_or_newer_by_its_first_two_numbers_as_numbers
    assert Plugins.older?("0.9.9", "0.10.0")
    refute Plugins.older?("0.10.0", "0.9.2")
    refute Plugins.older?("1.0.0", "0.12.0")
  end

  def test_a_gem_of_another_minor_number_stops_the_start_before_any_plugin_is_entered
    with_entry("old", %(raise "the plugin was entered")) do |folder|
      gems  = { "htmseek-old" => folder.join("old") }
      error = assert_raises(Htmseek::PluginError) { Plugins.load([ folder.join("old") ], gems:, versions: { "htmseek-old" => "0.3.9" }, ours: "0.4.0") }

      assert_equal Plugins.misfit("htmseek-old", "0.3.9", "0.4.0"), error.message
      refute_includes Plugins.loaded, folder.join("old/lib/htmseek-old.rb")
    end
  end

  def test_a_gem_of_another_minor_number_that_is_left_out_stops_nothing
    with_entry("old", %(raise "the plugin was entered")) do |folder|
      gems = { "htmseek-old" => folder.join("old") }

      assert_empty Plugins.load([ folder.join("old") ], gems:, without: %w[old], versions: { "htmseek-old" => "0.3.9" }, ours: "0.4.0")
    end
  end

  def test_every_plugin_gem_of_this_bundle_fits_this_htmseek
    assert_empty Plugins.versions.reject { |_, version| Plugins.fits?(version, Htmseek::VERSION) }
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
