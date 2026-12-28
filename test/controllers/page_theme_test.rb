require "test_helper"

# Which theme a page is painted in, and that it is known before the first paint
class PageThemeTest < ActionDispatch::IntegrationTest
  # The page of a collection has a head of its own, the others have the layout's
  PAGES = %w[/c/down-syndrome-research /collections].freeze

  # @return [Array<String>] the theme and what was chosen, of each page
  def themes(choice = nil)
    cookies[:theme] = choice if choice
    PAGES.map { |page| get(page) && css_select("html").first.then { [ it["data-theme"], it["data-theme-choice"] ] } }.uniq.sole
  end

  test "it is the dark one until another is chosen" do
    assert_equal %w[dark dark], themes
    assert_equal %w[light light], themes("light")
  end

  test "what is no theme is not taken" do
    assert_equal %w[dark dark], themes(%("><script>))
  end

  test "the settings say which one it is until then, if there is such a theme" do
    { "moss" => %w[moss moss], "system" => %w[dark system], "gone" => %w[dark dark] }.each do |name, shown|
      Htmseek::Settings.set("core", "default_theme", name, by: "ann@example.org")
      assert_equal shown, themes, name
    end
    Htmseek::Settings.set("core", "default_theme", "moss", by: "ann@example.org")
    assert_equal %w[light light], themes("light")
  end

  test "the settings are asked once for a page, and not at all when the browser chose" do
    asked = 0
    get_setting = Htmseek::Settings.method(:get)
    count = ->(*names, **more) { (asked += 1 if names.last == "default_theme") && nil || get_setting.call(*names, **more) }
    Htmseek::Settings.stub(:get, count) do
      get "/collections"
      assert_equal 1, asked
      cookies[:theme] = "light"
      get "/collections"
      assert_equal 1, asked
    end
  end

  test "for that of the system the script decides, before anything is painted" do
    assert_equal %w[dark system], themes("system")
    PAGES.each do |page|
      get page
      assert_select "head script[src='/js/theme.js']:not([type]):not([defer]):not([async])"
    end
  end

  test "the themes come after the values that every page begins with" do
    PAGES.each do |page|
      get page
      sheets = css_select("link[rel=stylesheet]").map { it["href"] }
      assert_operator sheets.index("/css/tokens.css"), :<, sheets.index("/themes.css")
    end
    get "/themes.css"
    assert_equal "text/css", response.media_type
    assert_includes response.body, '[data-theme="light"]'
  end

  # @return [Array<Array(String, Boolean)>] each theme the switch of a page offers, and whether it is the chosen one
  def offered(page)
    get page
    css_select("#rail select[data-theme-switch] option").map { [ it["value"], it["selected"].present? ] }
  end

  test "the switch offers every theme, a plugin's too, and has the chosen one" do
    cookies[:theme] = "moss"
    PAGES.each do |page|
      assert_equal [ [ "light", false ], [ "dark", false ], [ "moss", true ], [ "system", false ] ], offered(page)
    end
  end

  test "the sheet has a block for every theme, so a plugin's needs no code" do
    get "/themes.css"
    Htmseek.registry.themes.each { assert_includes response.body, "[data-theme=\"#{it.name}\"] {" }
    assert_includes response.body, '[data-theme="moss"]'
  end
end
