# The core knows nothing of PubMed: its tests pass with the plugins of the tests
# only. What the real plugins do is tested in test/plugins, with all of them.
namespace :htmseek do
  namespace :test do
    desc "Run the core's tests with only the plugins of the tests, and those of the pages without any (not beside another test run)"
    task core: %i[fakes none]

    task :fakes do
      with_plugins("test/fixtures/plugins", *FileList["test/**/*_test.rb"].exclude("test/plugins/**/*"))
    end

    task :none do
      with_plugins("", "test/controllers/any_plugins_test.rb", "test/htmseek/no_plugins_test.rb")
    end

    # @param folders [String] see HTMSEEK_PLUGINS in config/application.rb
    def with_plugins(folders, *files) = sh({ "HTMSEEK_PLUGINS" => folders, "RAILS_ENV" => "test" }, "bin/rails", "test", *files, verbose: false)
  end
end
