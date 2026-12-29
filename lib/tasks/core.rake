# The core knows nothing of PubMed: its tests pass with the plugins of the tests
# only. What the real plugins do is tested in test/plugins, with all of them.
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

    # Each part tells how far it is in a folder of its own (TEST_PROGRESS_DIR, see test/support/progress_file.rb),
    # so that who watches can tell the second from the first.
    #
    # @param folders [String] see HTMSEEK_PLUGINS in config/application.rb
    # @param part [String] of the two
    def with_plugins(folders, *files, part:)
      progress = ENV["TEST_PROGRESS_DIR"].to_s.then { File.join(it, part) unless it.empty? }
      sh({ "HTMSEEK_PLUGINS" => folders, "RAILS_ENV" => "test", "TEST_PROGRESS_DIR" => progress }, "bin/rails", "test", *files, verbose: false)
    end
  end
end
