# frozen_string_literal: true

require "test_helper"
require "support/htm_command"

# The kind that is the core's own, on the pages where the plugins' are
class CoreMemoriesPageTest < ActionDispatch::IntegrationTest
  include HtmCommand

  setup do
    @collection = make_collection
    sign_in
  end

  test "it is attached like any other, and a place without memories is refused in words" do
    place = "notes-#{SecureRandom.hex(3)}"
    given = { kind: "memories", name: "My notes", where: place, every_minutes: 1440 }
    get new_collection_source_path(@collection, kind: "memories")
    assert_response :success
    assert_includes response.body, "Memories of HTM"

    post collection_sources_path(@collection), params: { source: given }
    assert_response :unprocessable_content
    assert_includes response.body, "has no memories in this database"

    htm(place) { it.remember("Ferns like shade.") }
    post collection_sources_path(@collection), params: { source: given }
    assert_equal [ place ], Source.where(collection_id: @collection.id).select_map(:where)
  end

  test "the page of the plugins tells it beside the domain of the core" do
    get plugins_path

    assert_response :success
    assert_includes response.body, "Memories of HTM"
  end
end
