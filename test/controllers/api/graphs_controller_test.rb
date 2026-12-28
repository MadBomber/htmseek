require "test_helper"
require_relative "../../support/narrowing"

class GraphsControllerTest < ActionDispatch::IntegrationTest
  include Narrowing

  setup do
    fill_shelves
    fill_attic
  end

  test "a visitor has only so many of the whole graph" do
    Htmseek::Settings.set("core", "visitor_steps", 2, by: "me@example.org")
    Rails.cache.clear
    2.times { take(@shelf) }
    assert_response :success
    take(@shelf)

    assert_response :too_many_requests
  end

  test "what the page has already is not made again" do
    take(@shelf)
    etag = response.etag
    Htmseek::Export.stub(:page, ->(*, **) { flunk "It is made again." }) { take(@shelf, "HTTP_IF_NONE_MATCH" => etag) }

    assert_response :not_modified
  end

  test "after the collection has changed it is made again" do
    take(@shelf)
    etag = response.etag
    HTM.db[:htmseek_collections].where(id: @shelf.id).update(revision: Sequel[:revision] + 1)
    take(@shelf, "HTTP_IF_NONE_MATCH" => etag)

    assert_response :success
    assert_not_equal etag, response.etag
  end

  test "under another name it is another page" do
    take(@shelf)
    etag = response.etag
    @shelf.update(name: "Renamed shelf")
    take(@shelf, "HTTP_IF_NONE_MATCH" => etag)

    assert_response :success
  end

  test "of a private collection a visitor learns nothing" do
    take(@attic)

    assert_response :not_found
  end

  private
    def take(collection, headers = {}) = get("/c/#{collection.slug}/export/graph.html", headers:)
end
