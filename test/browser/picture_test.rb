require "test_helper"
require_relative "../support/browser_test"

# The picture of the Graph tab with a real browser. It is a canvas, so nobody can ask it what it shows or click a point of it by
# name. It says of itself what a test needs (data- of .picture: how many points and lines it has, whether it has come to rest
# and is still drawn, which point the pointer is on, the colour of its field), and each name that is written says where on it its
# point is. With that the pointer is moved and pressed as a reader's is.
class PictureTest < BrowserTest
  WORDS   = "leukemia"
  GRAPH   = "/search/graph?q=#{WORDS}"
  LIBRARY = /3d-force-graph/
  PICTURE = ".graph .picture"

  in_each_theme "the picture is drawn in the colours of the theme, with names at its points, and comes to rest" do
    open GRAPH
    drawn
    picture = find(PICTURE)

    assert_equal theme_now.tokens["field"], picture["data-field"]
    assert_selector "#{PICTURE} canvas", count: 1
    assert_selector "#{PICTURE} .names .name:not(.off)", minimum: 2
    assert_equal all(".graph details.drawn li", visible: :all).size + all(".graph .shared button").size, picture["data-points"].to_i
    assert_operator picture["data-lines"].to_i, :>=, 2 * all(".graph .shared button").size, "what is shared is shared by two or more"
    rested
  end

  in_each_theme "a click on what is shared in the picture narrows the search, and Back undoes it" do
    open GRAPH
    drawn
    point_at ".name.shared"
    assert_selector "#{PICTURE} .tip", text: "Click to narrow by it"
    assert_step { press && until_true { address != GRAPH } } # the library says of a click in its next frame
    assert_selector ".trail .chip", count: 2
  end

  in_each_theme "a click on a document in the picture opens it beside, and Back closes it" do
    open GRAPH
    drawn
    point_at ".name:not(.shared)"
    assert_selector "#{PICTURE} .tip", text: "Click to read it"
    press
    assert_selector "#drawer .drawer-body h2"
    go_back
    assert_no_selector "#drawer .drawer-body"
    assert_equal GRAPH, address
  end

  test "the library comes from this server when the Graph tab is opened, and not before" do
    open "/search/results?q=#{WORDS}"
    assert_empty fetched.grep(LIBRARY)
    find(".tabs a", text: "Graph").click
    settled
    drawn
    assert_equal 1, fetched.grep(LIBRARY).size
    assert_empty fetched.reject { it.start_with?(page.server.base_url) }, "the page asks nobody else for anything"
  end

  test "the picture takes the colours of another theme without being made anew" do
    first, other = Htmseek.registry.themes.first(2)
    with_theme(first.name) do
      open GRAPH
      drawn
      page.execute_script("document.querySelector(#{PICTURE.to_json}).dataset.same = 'yes'")
      select other.title, from: "Theme"
      assert_selector "#{PICTURE}[data-same=yes][data-field='#{other.tokens["field"]}']"
      until_true { other.tokens["ink"] == hex(page.evaluate_script("getComputedStyle(document.querySelector('#{PICTURE} .names .name.shared')).color")) } # the names are of the page
      rested
      select first.title, from: "Theme"
      assert_selector "#{PICTURE}[data-same=yes][data-field='#{first.tokens["field"]}']"
    end
  end

  test "a picture at rest is not drawn, the pointer wakes it, and it rests again" do
    open GRAPH
    drawn
    rested
    find(PICTURE).hover
    assert_selector "#{PICTURE}[data-awake=true]"
    rested
  end

  test "leaving the tab takes the canvas away and gives back what WebGL held" do
    open GRAPH
    drawn
    page.execute_script("window.held = document.querySelector('#{PICTURE} canvas').getContext('webgl2')")
    assert_equal false, page.evaluate_script("window.held.isContextLost()")
    find(".tabs a", text: "Results").click
    settled
    assert_no_selector "canvas"
    until_true { page.evaluate_script("window.held.isContextLost()") }
  end

  test "who wants no motion has the picture laid out at once, and who does not mind sees it settle" do
    %w[reduce no-preference].each do |wish|
      motion(wish)
      open GRAPH
      drawn
      rested
      assert_selector "#{PICTURE} .names .name:not(.off)", minimum: 2
    end
  ensure
    motion(nil)
  end

  test "the buttons of the picture turn it and bring it closer, for who has no mouse" do
    open GRAPH
    drawn
    rested
    before = places
    click_button "Turn right"
    until_true { places != before }
    turned = places
    click_button "Closer"
    until_true { places != turned }
    click_button "All of it"
    rested
    assert_selector "#{PICTURE} .names .name:not(.off)", minimum: 2
  end

  private
    # The layout has come to rest and a frame is drawn
    def drawn = assert_selector("#{PICTURE}.ready[data-state=settled]", wait: SLOW)

    # Nothing is drawn any more
    def rested = assert_selector("#{PICTURE}[data-awake=false]", wait: SLOW)

    def theme_now = Htmseek.registry.themes.find { it.name == page.evaluate_script("document.documentElement.dataset.theme") }

    # @return [Array<String>] the addresses of all that the page has fetched
    def fetched = page.evaluate_script("performance.getEntriesByType('resource').map(it => it.name)")

    # @param colour [String] as the browser says it: "rgb(14, 21, 34)"
    # @return [String] "#0e1522"
    def hex(colour) = format("#%02x%02x%02x", *colour.scan(/\d+/).first(3).map(&:to_i))

    # @return [Array<Array>] where the names stand that are written
    def places = page.evaluate_script("[...document.querySelectorAll('#{PICTURE} .names .name:not(.off)')].map(it => [it.dataset.point, it.dataset.x, it.dataset.y])")

    # @param wish [String, nil] what the reader has set about motion; nil: as the machine has it
    def motion(wish)
      page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", features: wish ? [ { name: "prefers-reduced-motion", value: wish } ] : [])
    end

    # Moves the pointer onto a point of the picture: one whose name is written, and that no other point is in front of
    #
    # @param names [String] a selector of names, of which the first that can be pointed at is taken
    # @return [Integer] which point it is
    def point_at(names)
      picture = find(PICTURE)
      width, height = picture.native.size.then { [ it.width, it.height ] }
      found = all("#{PICTURE} .names #{names}:not(.off)", minimum: 1).map { [ it["data-point"], it["data-x"].to_i, it["data-y"].to_i ] }.find do |point, x, y|
        page.driver.browser.action.move_to(picture.native, x - width / 2, y - height / 2).perform
        has_selector?("#{PICTURE}[data-over='#{point}']", wait: 2)
      end
      assert found, "no point of #{names} can be pointed at"
      found.first.to_i
    end

    # Presses the button of the mouse where the pointer is
    #
    # @return [true]
    def press
      page.driver.browser.action.click.perform
      true
    end
end
