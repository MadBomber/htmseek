require "test_helper"

class PluginsControllerTest < ActionDispatch::IntegrationTest
  test "the page is still being built, and says so" do
    sign_in
    get plugins_path
    assert_response :not_implemented
    assert_select "h2", "Plugins"
    assert_select "#rail-plugins[aria-current=page]"
  end
end
