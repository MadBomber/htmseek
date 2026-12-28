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
end
