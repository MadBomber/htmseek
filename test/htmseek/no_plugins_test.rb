# frozen_string_literal: true

require_relative "test_helper"
require "open3"

# HTMseek without a single plugin starts, and its pages say what is missing
class NoPluginsTest < Minitest::Test
  SCRIPT = <<~'RUBY'
    # HTM opens its whole pool at once, and the server has connections for all who test on it. One thread needs few.
    HTM.config.database.pool_size = 2
    app = Rack::MockRequest.new(Rails.application)
    slug = MemoryFixture::SLUG rescue "down-syndrome-research"
    puts JSON.generate(sources: Htmseek.registry.sources.size, home: app.get("/").status, page: app.get("/c/#{slug}").status, list: app.get("/collections").body[/its domain, \w+, is missing/])
  RUBY

  # The one source is the core's own, of the memories that the htm command wrote
  def test_it_starts_and_opens_what_is_there
    env = { "HTMSEEK_PLUGINS" => "", "RAILS_ENV" => "test" }
    out, status = Open3.capture2e(env, Rails.root.join("bin/rails").to_s, "runner", SCRIPT)

    assert_predicate status, :success?, out
    assert_equal({ "sources" => 1, "home" => 302, "page" => 200, "list" => "its domain, #{Collection.first(slug: MemoryFixture::SLUG).domain}, is missing" }, JSON.parse(out.lines.last))
  end
end
