require "test_helper"

class SettingsControllerTest < ActionDispatch::IntegrationTest
  ADDRESSES = %w[/settings /settings/core].freeze

  def sign_in_without_rights
    User.create!(email_address: "other@example.org", password: "long enough", admin: false)
    post session_path, params: { email_address: "other@example.org", password: "long enough" }
  end

  def saved = Setting.order(:key).select_map(%i[section key value updated_by])

  def save(section, **values) = patch(settings_section_path(section), params: { settings: values })

  test "a visitor is sent to sign in and changes nothing" do
    ADDRESSES.each do |address|
      get address
      assert_redirected_to new_session_path
    end
    save("core", graph_limit: "80")
    assert_redirected_to new_session_path
    delete setting_path("core", "graph_limit")
    assert_redirected_to new_session_path
    assert_empty saved
  end

  test "somebody who is no administrator is refused" do
    sign_in_without_rights
    ADDRESSES.each do |address|
      get address
      assert_response :forbidden
      assert_select ".empty h2", "For administrators"
      assert_select ".setrow", 0
    end
    save("core", graph_limit: "80")
    assert_response :forbidden
    delete setting_path("core", "graph_limit")
    assert_response :forbidden
    assert_empty saved
    get collections_path
    assert_select "#rail-settings", 0
    assert_select "#rail-plugins"
  end

  test "an administrator sees the sections by group, and each key" do
    sign_in
    get settings_path
    assert_response :success
    assert_select ".seclist h3", "Core"
    assert_select ".seclist h3", "Sources"
    assert_select ".seclist a[aria-current=page] span", "core"
    assert_select "#rail-settings[aria-current=page]"
    assert_select ".setrow", Htmseek::Settings.find("core").keys.size
    assert_select "#setting-graph_limit input[type=number][value='60'][min='10'][max='500']"
    assert_select "#setting-graph_limit .state", /default: 60/
    assert_select "#setting-graph_limit input[type=submit]", 0
    assert_select "#setting-offer_forget input[type=checkbox][checked]"
    assert_select "#setting-htm_threads .badge", "needs a restart"
    assert_select "#setting-graph_limit .badge", 0
  end

  test "a section of a source, from a fake plugin" do
    sign_in
    get settings_section_path("shelf")
    assert_select "h2", "Shelf"
    assert_select ".titled .mono", "htmseek-shelf"
    assert_select "#setting-order select option[selected]", "title"
    assert_select "#setting-when_changed select option[selected]", "replace"
    save("shelf", limit: "8", dusty: "true", order: "title")
    assert_redirected_to settings_section_path("shelf")
    assert_equal [ [ "shelf", "dusty", true, "me@example.org" ], [ "shelf", "limit", 8, "me@example.org" ] ], saved
  end

  test "what changed is saved, shown with who did it, and reset" do
    sign_in
    save("core", graph_limit: "80", whole_up_to: "8000", offer_forget: "true")
    follow_redirect!
    assert_select ".notice", "Saved: graph_limit."
    assert_select "#setting-graph_limit input[value='80']"
    assert_select "#setting-graph_limit .state", /changed .* by me@example.org/
    assert_select "#setting-graph_limit input[type=submit][form=reset-graph_limit]"
    assert_select "form#reset-graph_limit"
    assert_select ".foot", /Last changed .* by me@example.org/
    save("core", graph_limit: "80")
    assert_equal "Nothing was changed.", flash[:notice]
    delete setting_path("core", "graph_limit")
    assert_response :see_other
    assert_empty saved
    assert_equal 60, Htmseek::Settings.get("core", "graph_limit")
  end

  test "what cannot be is said in words and nothing is saved" do
    sign_in
    save("core", graph_limit: "5000", search_results: "12")
    assert_response :unprocessable_content
    assert_select "#setting-graph_limit .problem", "graph_limit must be 500 or less"
    assert_select "#setting-graph_limit input[value='5000']"
    assert_empty saved
  end

  test "what is not there" do
    sign_in
    get settings_section_path("opinions")
    assert_response :not_found
    save("opinions", depth: "1")
    assert_response :not_found
    delete setting_path("core", "colour")
    assert_response :not_found
    patch settings_section_path("core")
    assert_response :bad_request
  end

  test "what was saved for a plugin that is gone is not shown and is kept" do
    sign_in
    Htmseek::Settings.store.write("opinions", "depth", 3, by: "me@example.org")
    get settings_path
    assert_no_match(/opinions/, response.body)
    save("core", graph_limit: "80")
    assert_equal %w[opinions core].sort, Setting.select_map(:section).sort
  end

  test "signing in is limited by the setting" do
    Htmseek::Settings.set("core", "sign_in_tries", 3, by: "me@example.org")
    4.times { post session_path, params: { email_address: "me@example.org", password: "wrong" } }
    assert_equal "Try again later.", flash[:alert]
  end
end
