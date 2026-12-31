require_relative "boot"

require "rails/all"
require_relative "htm"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

# The plugins, before the application is initialized: Rails has to see their engines.
# They are the gems of the Gemfile's group plugins, which Bundler has not required, and the folders
# of plugins/: that is what "plugins" means in HTMSEEK_PLUGINS, and what it is when nobody sets it.
# The tests have the made-up ones as well. lib/htmseek/plugins.rb says what else it can name.
require_relative "../lib/htmseek/plugin_api"
ENV["HTMSEEK_PLUGINS"] ||= "plugins:test/fixtures/plugins" if Rails.env.test?
Htmseek::Plugins.load(Htmseek::Plugins.paths, without: Htmseek::Plugins.without)
Htmseek.registry.check!

module Htmseek
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 8.1

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    config.autoload_lib(ignore: %w[assets tasks htmseek htmseek.rb])

    # What a page asks for by number and is not there
    config.action_dispatch.rescue_responses["Sequel::NoMatchingRow"] = :not_found

    config.active_storage.variant_processor = :disabled # no pictures are uploaded

    # The jobs have a database of their own, in every environment
    config.solid_queue.connects_to = { database: { writing: :queue } }

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    # config.time_zone = "Central Time (US & Canada)"
    # config.eager_load_paths << Rails.root.join("extras")
  end
end
