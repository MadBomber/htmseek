# The core knows nothing of PubMed: its tests pass with the plugins of the tests
# only. What the real plugins do is tested in test/plugins, with all of them: a plugin's own tests in
# test/plugins/<name>, and those of the application with it installed in test/plugins/installed/<name>.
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

    desc "The same with one source: htmseek:test:source[web]"
    task :source, [ :name ] do |_, given|
      require_relative "../../test/support/plugin_sets"
      line, passed = source_set(given[:name].to_s)
      puts "", line
      abort "The set #{given[:name]} did not pass." unless passed
    end

    # Runs one set and lets what it says through. It does not end the task: the sets after it run all the same.
    #
    # @param source [String] see PluginSets::SOURCES
    # @return [Array(String, Boolean)] its line, and whether it passed
    def source_set(source)
      own = PluginSets.own(source)
      abort "The set #{source} has no tests of its own in test/plugins/#{source}: nothing was run." if own.empty?

      env    = { "HTMSEEK_PLUGINS" => PluginSets.folders(source), "RAILS_ENV" => "test", "TEST_PROGRESS_DIR" => progress_of(source) }
      output = +""
      status = Open3.popen2e(env, "bin/rails", "test", *PluginSets.core, *own) do |_, said, thread|
        said.each_line { output << it && $stdout.print(it) }
        thread.value
      end
      [ PluginSets.line(source, output, status.success?), PluginSets.passed?(output, status.success?) ]
    rescue PluginSets::Unknown => e
      abort e.message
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
