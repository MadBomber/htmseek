require "test_helper"

# Where you are, in the page header
class CrumbsTest < ActionDispatch::IntegrationTest
  test "only the pages of the sources lead back to the sources" do
    sign_in
    get collection_sources_path(fixture_collection)
    assert_select "nav.crumbs a", "Sources"
    get collections_path
    assert_select "nav.crumbs a", 0
  end
end
