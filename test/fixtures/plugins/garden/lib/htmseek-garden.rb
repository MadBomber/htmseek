# frozen_string_literal: true

require_relative "htmseek/garden"

Htmseek.register "htmseek-garden", title: "Garden", role: "Reads about plants, for the tests" do |plugin|
  plugin.domain Htmseek::Garden::DOMAIN
  plugin.theme  Htmseek::Garden::MOSS
  plugin.extension "stickers", title: "Stickers"
end
