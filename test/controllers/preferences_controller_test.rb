require "test_helper"

# The page of what a browser keeps for its reader: the height of the pointer, for the tooltips. The server keeps
# nothing of it, so the page is the same for everybody and needs no login.
class PreferencesControllerTest < ActionDispatch::IntegrationTest
  test "the page is open to a visitor, and the rail leads to it and marks it" do
    get preferences_path
    assert_response :success
    assert_select "h1", "Preferences"
    assert_select "#rail-preferences[href='#{preferences_path}'][aria-current=page]"
    get collection_path(fixture_collection)
    assert_select "#rail-preferences[href='#{preferences_path}']"
  end

  test "who is signed in has it in the rail as well" do
    sign_in
    get collections_path
    assert_select "#rail-preferences[href='#{preferences_path}']"
  end

  test "the slider has the limits that the script keeps to, and the form sends nothing to the server" do
    get preferences_path
    script = Rails.root.join("public/js/tips/pointer.js").read
    limits = script[/SMALLEST = (\d+), LARGEST = (\d+)/] && [ $1, $2 ]
    assert_equal [ PreferencesHelper::SMALLEST.to_s, PreferencesHelper::LARGEST.to_s ], limits
    assert_select "form#pointer:not([action]):not([method])" do
      assert_select "input[type=range][name=size][min='#{limits.first}'][max='#{limits.last}']"
      assert_select "input[type=radio][name=place]", 2
      assert_select "input[type=radio][name=place][value=above], input[type=radio][name=place][value=below]", 2
      assert_select "label[for=pointer-size]", "The height of your pointer"
      assert_select "button[type=button][name=usual]"
    end
    assert_select "script[type=module][src='/js/preferences.js']"
  end

  test "the page has a thing with a tooltip to try, and nothing has a title" do
    get preferences_path
    assert_select ".tryout button[data-tip]"
    assert_select "#follows"
    assert_select "body [title]", 0
  end

  test "every page of the layout loads the tooltips" do
    get preferences_path
    assert_select "script[type=module][src='/js/tips.js']"
    sign_in
    get collections_path
    assert_select "script[type=module][src='/js/tips.js']"
  end

  test "the pages of the server say what more they have to say with data-tip, never with a title" do
    sign_in
    [ collections_path, jobs_path, collection_sources_path(fixture_collection), plugins_path ].each do |address|
      get address
      assert_response :success, address
      assert_select "body [title]", { count: 0 }, "#{address} has a title, which a large pointer covers: tipped(…) of TipsHelper"
    end
  end
end
