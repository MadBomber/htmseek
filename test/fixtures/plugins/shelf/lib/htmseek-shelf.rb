# frozen_string_literal: true

require_relative "htmseek/shelf"

root = Pathname(__dir__).join("..").expand_path

Htmseek.register "htmseek-shelf", title: "Shelf", role: "Books on a shelf in memory, for the tests" do |plugin|
  plugin.source   Htmseek::Shelf::Source
  plugin.source   Htmseek::Shelf::Catalogue
  plugin.enricher Htmseek::Shelf::Watering
  plugin.enricher Htmseek::Shelf::Stickers
  plugin.facets   Htmseek::Shelf::FACETS
  plugin.views    Htmseek::Shelf::VIEWS
  plugin.settings root.join("config/settings.yml")
  plugin.settings root.join("config/catalogue.yml")
  plugin.assets   root.join("public")
  if defined?(Rails::Engine)
    require_relative "htmseek/shelf/engine"
    plugin.engine Htmseek::Shelf::Engine
  end
end
