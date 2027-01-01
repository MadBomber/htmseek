require "test_helper"

class PluginsControllerTest < ActionDispatch::IntegrationTest
  test "it shows what is installed, with the settings as links for an administrator" do
    sign_in
    Htmseek::Plugins.stub(:idle, {}) { get plugins_path } # where this runs with the made-up plugins only, the real ones of the bundle are idle
    assert_response :success
    assert_select "#rail-plugins[aria-current=page]"
    assert_select "#sources h3", "Shelf"
    assert_select "#domains h3", "Garden"
    assert_select "#extensions h3", "Stickers"
    assert_select "#sources a[href='/settings/shelf']", "Shelf"
    assert_select ".notice.bad", 0
  end

  test "somebody else reads the same, without the links" do
    User.create!(email_address: "other@example.org", password: "long enough", admin: false)
    post session_path, params: { email_address: "other@example.org", password: "long enough" }
    get plugins_path
    assert_response :success
    assert_select "#sources h3", "Shelf"
    assert_select "a[href^='/settings/']", 0
  end

  test "it opens with no plugins, and says which are gone" do
    core = Htmseek::Registry.new.tap { Htmseek::Core.register(it) }
    collection = make_collection("Beds", domain: "garden")
    Source.create(collection_id: collection.id, kind: "shelf", name: "Back wall", where: "main", every_hours: 24)
    sign_in
    Htmseek.stub(:registry, core) { get plugins_path }
    assert_response :success
    assert_equal [ "Memories of HTM" ], css_select("#sources h3").map { it.text.strip }, "the one that the core brings"
    assert_select "#extensions p", "None is installed."
    assert_select ".notice.bad", /shelf sources is not installed: Back wall is not read/
    assert_select ".notice.bad", /the domain garden is not installed/
  end

  test "a folder that hides the gem of its name is named" do
    sign_in
    Htmseek::Plugins.stub(:hiding, { "web" => "plugins/web is loaded, and not the gem htmseek-web of the bundle." }) { get plugins_path }
    assert_select ".notice", /plugins\/web is loaded, and not the gem/
  end

  test "a plugin that is in the bundle and was not loaded is named, with the reason" do
    sign_in
    Htmseek::Plugins.stub(:idle, { "web" => "htmseek-web is installed and not loaded: HTMSEEK_PLUGINS leaves it out (-web). Its sources are not read." }) { get plugins_path }
    assert_response :success
    assert_select ".notice.bad", "htmseek-web is installed and not loaded: HTMSEEK_PLUGINS leaves it out (-web). Its sources are not read."
  end

  test "two plugins that describe one vocabulary differently are told of, and everything else is there" do
    torn = Htmseek::Registry.new.tap { Htmseek::Core.register(it) }
    %w[Plants Herbs].each { |title| torn.register("htmseek-#{title.downcase}", title:) { it.vocabularies Htmseek::Vocabulary.new(name: "plants", title:) } }
    sign_in
    Htmseek.stub(:registry, torn.check!) { get plugins_path }
    assert_response :success
    assert_select ".notice:not(.bad)", /The vocabulary "plants" is described differently by htmseek-plants and htmseek-herbs/
  end

  test "a visitor is asked to sign in" do
    get plugins_path
    assert_redirected_to new_session_path
  end
end
