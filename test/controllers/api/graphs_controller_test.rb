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

  # Issue 84: who raised the limit was answered with the old page
  test "with another limit it is another page, with the same one it is known" do
    take(@shelf)
    etag = response.etag
    take(@shelf, "HTTP_IF_NONE_MATCH" => etag)

    assert_response :not_modified
    Htmseek::Settings.set("core", "graph_limit", Htmseek::Settings.get("core", "graph_limit") + 1, by: "me@example.org")
    take(@shelf, "HTTP_IF_NONE_MATCH" => etag)

    assert_response :success
  end

  test "the page of a narrowed search has only its documents" do
    take(@shelf, {}, "f=facet.room.cellar")

    assert_response :success
    assert_equal %w[Beets Leeks], drawn.pluck("title").sort
    take(@shelf)
    assert_equal BOOKS.size, drawn.size
  end

  test "another search is another page" do
    take(@shelf, {}, "f=facet.room.cellar")
    take(@shelf, { "HTTP_IF_NONE_MATCH" => response.etag }, "f=facet.room.attic")

    assert_response :success
  end

  test "what one of its documents leads to is a line, when the other is of the search too" do
    lead(:lilies, mosses: "embed", thyme: "link")
    take(@shelf, {}, "f=facet.room.hall")
    titles = drawn.to_h { it.values_at("id", "title") }

    assert_equal [ %w[Lilies Mosses] ], page_data["links"].map { titles.values_at(it["from"], it["to"]) }
  end

  test "a page with more links than are drawn says how many are not" do
    lead(:lilies, mosses: "embed", roses: "link")
    take(@shelf, {}, "f=facet.room.hall")
    assert_equal 0, page_data["links_left_out"]

    stub_const(Htmseek::Drawing, :LINKS, 1) { take(@shelf, {}, "f=facet.room.hall") }
    assert_equal [ 2, 1 ], [ page_data["links"].size * 2, page_data["links_left_out"] ]
  end

  test "the page has as many documents as the tab draws, and says when that is not all" do
    Htmseek::Settings.set("core", "graph_limit", 10, by: "me@example.org")
    { "" => 10, "documents=3" => 3, "documents=all" => BOOKS.size }.each do |asked, drawn_then|
      take(@shelf, {}, asked)

      assert_response :success
      assert_equal drawn_then, drawn.size, asked
      assert_equal [ BOOKS.size, true ], page_data.values_at("total", "exact"), "from which the page says how much of it is drawn"
    end
  end

  test "the page knows of a document what a click on it shows, and of none that it does not draw" do
    take(@shelf, {}, "f=facet.room.cellar")

    assert_equal drawn.map { it["id"].to_s }.sort, page_data["details"].keys.sort
    assert_includes page_data["details"].values.pluck("text"), "Beets are kept in sand."
    assert_equal "Garden shelf", page_data["title"]
  end

  test "of a private collection a visitor learns nothing" do
    take(@attic)

    assert_response :not_found
  end

  private
    def take(collection, headers = {}, query = nil) = get("/c/#{collection.slug}/export/graph.html#{"?#{query}" if query}", headers:)

    # @return [Hash] what the page draws
    def page_data = JSON.parse(response.body[%r{<script type="application/json" id="drawing">(.*?)</script>}m, 1])
    def drawn = page_data["documents"]
end
