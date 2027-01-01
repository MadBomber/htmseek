# The core knows nothing of PubMed: its tests pass with the plugins of the tests
# only. What the real plugins do is tested in test/plugins, with all of them: a plugin's own tests in
# test/plugins/<name>, or in its gem when it is one, and those of the application with it installed in
# test/plugins/installed/<name>.
require "open3"

namespace :htmseek do
  namespace :test do
    desc "Run the core's tests with only the plugins of the tests, and those of the pages without any (not beside another test run)"
    task core: %i[fakes none]

    task :fakes do
      with_plugins("test/fixtures/plugins", *FileList["test/**/*_test.rb"].exclude("test/plugins/**/*"), part: "1-fakes")
    end

    task :none do
      with_plugins("", "test/controllers/any_plugins_test.rb", part: "2-none")
    end

    # What a source needs is what its registration declares (plugin.needs), read from the registry of
    # this process, where all of plugins/ is loaded: pubmed alone is pubmed with biomedical.
    desc "Run the core's tests and a source's own with that source and the plugins it needs as the only real ones, for every source in turn (not beside another test run)"
    task :sources do
      require_relative "../../test/support/plugin_sets"
      ended = PluginSets::SOURCES.map { source_set(it) }
      puts "", ended.map(&:first)
      abort "Not every set passed." unless ended.all?(&:last)
    end

    desc "The same with one source: htmseek:test:source[web]. With the source from a folder, such as a checkout of its gem, and not as it is installed: htmseek:test:source[web,../htmseek-web]"
    task :source, [ :name, :folder ] do |_, given|
      require_relative "../../test/support/plugin_sets"
      line, passed = source_set(given[:name].to_s, from: given[:folder])
      puts "", line
      abort "The set #{given[:name]} did not pass." unless passed
    end

    desc "Run the own tests of the plugin in a folder, such as a checkout of its gem, with it and the plugins its gemspec depends on as the only real ones: htmseek:test:plugin[../htmseek-web]"
    task :plugin, [ :folder ] do |_, given|
      require_relative "../../test/support/plugin_sets"
      name, said, passed = plugin_tests(File.expand_path(given[:folder].to_s))
      puts "", "Plugin #{name} (#{File.expand_path(given[:folder].to_s)}): #{said}"
      abort "The tests of #{name} did not pass." unless passed
    end

    # The application's tests of a plugin (test/plugins/installed/<name>) name what is not public and need the database,
    # so they are no part of the plugin's gem. This runs them with the plugin from a folder: what a change of a gem that
    # is no source, and so has no set, is proved with before the lock names it. With them run the application's rules
    # for the files of every plugin (PluginSets::RULES), which read the plugin from that folder.
    desc "Run the application's tests of the plugin in a folder as it is installed (test/plugins/installed/<name>), beside all that comes with HTMseek (needs the test database): htmseek:test:installed[../htmseek-pages]"
    task :installed, [ :folder ] do |_, given|
      require_relative "../../test/support/plugin_sets"
      folder = File.expand_path(given[:folder].to_s)
      name, said, passed = installed_tests(folder)
      puts "", "Plugin #{name} installed (#{folder}): #{said}"
      abort "The application's tests of #{name} installed did not pass." unless passed
    end

    # The own tests of a plugin left the suite when it became a gem. This counts them again, at the revision that
    # Gemfile.lock names: a change of the core that breaks a plugin is seen here and not first in the gem's CI.
    desc "Run the own tests of every plugin that is a gem of the bundle, each as htmseek:test:plugin runs them (not beside another test run)"
    task :gems do
      require_relative "../../test/support/plugin_sets"
      ended = Htmseek::Plugins.gems.values.map { plugin_tests(it.to_s) }
      puts "", PluginSets.gems_line(ended.map { it.first(2) })
      abort "Not every plugin that is a gem passed its own tests." unless ended.any? && ended.all?(&:last)
    end

    # @param folder [String] of a plugin, from the root of the disk
    # @return [Array(String, String, Boolean)] its short name, how its own tests ended, and whether they passed
    def plugin_tests(folder)
      name = PluginSets.named(folder) or abort "There is no plugin in #{folder}: it has no lib/htmseek-<name>.rb."
      own  = PluginSets.brought(folder)
      abort "The plugin #{name} has no tests in #{folder}/test: nothing was run." if own.empty?

      output, success = run_tests(PluginSets.beside(folder), own, part: name)
      [ name, PluginSets.ended(output, success), PluginSets.passed?(output, success) ]
    end

    # @param folder [String] of a plugin, from the root of the disk
    # @return [Array(String, String, Boolean)] its short name, how the application's tests of it ended, and whether they passed
    def installed_tests(folder)
      name  = PluginSets.named(folder) or abort "There is no plugin in #{folder}: it has no lib/htmseek-<name>.rb."
      files = PluginSets.as_installed(name, home: folder)
      abort "There are no tests of #{name} as it is installed, neither in #{folder}/test/installed nor in test/plugins/installed/#{name}: nothing was run." if files.empty?

      output, success = run_tests(PluginSets.among(folder), [ *files, *PluginSets.rules ], part: "#{name}-installed", installed: true)
      [ name, PluginSets.ended(output, success), PluginSets.passed?(output, success) ]
    end

    # Runs one set and lets what it says through. It does not end the task: the sets after it run all the same.
    #
    # @param source [String] see PluginSets::SOURCES
    # @param from [String, nil] a folder to take the source from, and not as it is installed
    # @return [Array(String, Boolean)] its line, and whether it passed
    def source_set(source, from: nil)
      from &&= File.expand_path(from)
      home = PluginSets.home(source, from:)
      own  = PluginSets.own(source, home:)
      PluginSets.empty(source, own:, home:)&.then { abort it }

      output, success = run_tests(PluginSets.folders(source, from:), [ *PluginSets.core, *own, *PluginSets.rules ].uniq, part: source, installed: true)
      [ PluginSets.line(source, output, success), PluginSets.passed?(output, success) ]
    rescue PluginSets::Unknown => e
      abort e.message
    end

    # Runs test files in a process of its own, and lets what it says through. The application's lib folder is
    # where Ruby looks from the start: a test of a gem requires "htmseek/contracts" by its name, before anything
    # of the application is loaded.
    #
    # @param plugins [String] its HTMSEEK_PLUGINS
    # @param files [Array<String>]
    # @param part [String] see progress_of
    # @param installed [Boolean] whether the plugins' tests for HTMseek with them installed are run; else they are skipped
    # @return [Array(String, Boolean)] what it said, and whether the process ended well
    def run_tests(plugins, files, part:, installed: false)
      env    = { "HTMSEEK_PLUGINS" => plugins, "RAILS_ENV" => "test", "TEST_PROGRESS_DIR" => progress_of(part), "RUBYLIB" => PluginSets.library, "HTMSEEK_TEST_INSTALLED" => ("yes" if installed) }
      output = +""
      status = Open3.popen2e(env, "bin/rails", "test", *files) do |_, said, thread|
        said.each_line { output << it && $stdout.print(it) }
        thread.value
      end
      [ output, status.success? ]
    end

    # @param part [String]
    # @return [String, nil] its folder below TEST_PROGRESS_DIR; nil when nobody watches
    def progress_of(part) = ENV["TEST_PROGRESS_DIR"].to_s.then { File.join(it, part) unless it.empty? }

    # Each part tells how far it is in a folder of its own (TEST_PROGRESS_DIR, see test/support/progress_file.rb),
    # so that who watches can tell the second from the first.
    #
    # @param folders [String] see HTMSEEK_PLUGINS in config/application.rb
    # @param part [String] of the two
    def with_plugins(folders, *files, part:)
      sh({ "HTMSEEK_PLUGINS" => folders, "RAILS_ENV" => "test", "TEST_PROGRESS_DIR" => progress_of(part) }, "bin/rails", "test", *files, verbose: false)
    end
  end
end
