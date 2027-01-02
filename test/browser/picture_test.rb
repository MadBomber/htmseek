require "test_helper"
require_relative "../support/browser_test"
require_relative "../support/pictured"

# The picture of the Graph tab with a real browser. It is a canvas, so nobody can ask it what it shows or click a point of it by
# name. It says of itself whether it has come to rest and which point the pointer is on (data- of .picture), and each name that
# is written says where on it its point is. With that the pointer is moved and pressed as a reader's is. What was drawn is asked
# of the scene, of WebGL and of the screen, see Pictured.
class PictureTest < BrowserTest
  include Pictured

  WORDS   = "leukemia"
  GRAPH   = "/search/graph?q=#{WORDS}"
  LIBRARY = /3d-force-graph/

  in_each_theme "the picture is drawn in the colours of the theme, with names at its points, and comes to rest" do
    open GRAPH
    drawn

    assert_equal theme_now.tokens["field"], field_seen
    assert_colours_of theme_now
    assert_selector "#{PICTURE} canvas", count: 1
    assert_selector "#{PICTURE} .names .name:not(.off)", minimum: 2
    shared = all(".graph .shared button.sug")
    assert_equal documents.size + shared.size + 1, made[:points], "and the search itself"
    assert_equal shared.sum { it.find(".num").text.to_i } + documents.size, made[:lines], "one from each that is shared to each document that has it, and one from the search to each"
    rested
  end

  in_each_theme "a click on what is shared in the picture narrows the search, and Back undoes it" do
    open GRAPH
    drawn
    point = point_at(".name.shared")
    assert_selector FOLLOWS, text: "Click to narrow by it"
    assert_step { press && until_true { address != GRAPH } } # the library says of a click in its next frame
    assert_selector ".trail .chip", count: 2
    narrowed = address
    open GRAPH
    all(".graph .shared button.sug")[point - documents.size].click
    until_true { address != GRAPH }
    assert_equal address, narrowed, "the one that was pointed at, as its button in the list does"
  end

  in_each_theme "a click on a document in the picture opens it beside, and Back closes it" do
    open GRAPH
    drawn
    title = documents[point_at(".name:not(.shared):not(.asked)")]
    assert_selector FOLLOWS, text: "Click to read it"
    press
    assert_selector "#drawer .drawer-body h2", exact_text: title
    go_back
    assert_no_selector "#drawer .drawer-body"
    assert_equal GRAPH, address
  end

  # A hand that is not steady moves the mouse between pressing and letting go. 4 and 5 px are 6.4 on the slant
  test "a click during which the mouse moves a little is a click, and turns nothing" do
    open GRAPH
    drawn
    title = documents[point_at(".name:not(.shared):not(.asked)")]
    rested
    before = places
    page.driver.browser.action.click_and_hold.move_by(4, 5).perform
    rested
    assert_equal before, places
    page.driver.browser.action.move_by(-3, -9).release.perform
    assert_selector "#drawer .drawer-body h2", exact_text: title
  end

  test "a drag that begins on a point turns the picture and opens nothing, also when it comes back" do
    open GRAPH
    drawn
    point_at ".name:not(.shared):not(.asked)"
    before = places
    page.driver.browser.action.click_and_hold.move_by(60, 0).perform
    until_true { places != before }
    page.driver.browser.action.move_by(-60, 0).release.perform
    rested
    assert_equal GRAPH, address
    assert_no_selector "#drawer .drawer-body"
  end

  # The drawer takes some of the picture's room
  test "after a click the picture is fitted to the room beside the drawer, and to all of it when the drawer is closed" do
    open GRAPH
    drawn
    keep_camera
    point = point_at(".name:not(.shared):not(.asked)")
    wide = find("#{PICTURE} canvas").native.size.width
    before = rims(point)
    press
    assert_selector "#drawer .drawer-body h2"
    until_true { find("#{PICTURE} canvas").native.size.width < wide }
    rested
    assert rims(point).all? { it.abs < 1 }, "the point that was clicked is cut off: #{rims(point)}"
    go_back
    assert_no_selector "#drawer .drawer-body"
    until_true { find("#{PICTURE} canvas").native.size.width == wide }
    rested
    before.zip(rims(point)) { |was, is| assert_in_delta was, is, 0.02 }
  end

  test "who turned the picture keeps the view when the drawer opens and closes" do
    open GRAPH
    drawn
    keep_camera
    point_at ".name:not(.shared):not(.asked)"
    wide = find("#{PICTURE} canvas").native.size.width
    fitted = view_from
    page.driver.browser.action.click_and_hold.move_by(60, 0).release.perform
    until_true { view_from != fitted }
    rested
    turned = view_from
    find(".graph details.drawn summary").click
    first(".graph details.drawn li button").click
    until_true { find("#{PICTURE} canvas").native.size.width < wide }
    rested
    assert_equal turned, view_from
    go_back
    until_true { find("#{PICTURE} canvas").native.size.width == wide }
    rested
    assert_equal turned, view_from
  end

  # The browser takes the pointer of a finger away as soon as it is lifted, before the library says of the click
  test "a tap on a point opens it, however short it is, and whether the picture rests or is drawn" do
    open GRAPH
    drawn
    title = documents[point = point_at(".name:not(.shared):not(.asked)")]
    place = place_of(point) # where it is again when the drawer is closed: the picture is fitted to its room
    size = find("#{PICTURE} canvas").native.size
    pointer_away
    [ 0, 0.02, 0.05, 0.1 ].product([ true, false ]).each do |held, resting|
      rested if resting
      finger(place, held:)
      assert_selector "#drawer .drawer-body h2", exact_text: title
      go_back
      assert_no_selector "#drawer .drawer-body"
      until_true { find("#{PICTURE} canvas").native.size == size } # the drawer had taken some of its room
    end
  end

  test "on a phone a finger scrolls the page over the picture and turns it sideways, and a tap after either counts" do
    resize NARROW
    open GRAPH
    drawn
    x, y = place_of(point_at(".name.shared"))
    pointer_away
    rested
    top = frame_top
    finger(*(0..10).map { [ x, y - it * 12 ] })
    until_true { frame_top < top - 50 }
    assert_equal GRAPH, address
    assert_a_tap_counts

    before, top = places, frame_top
    finger(*(0..10).map { [ 100 + it * 12, top + 200 ] })
    until_true { places != before }
    assert_equal top, frame_top, "the page stays where it is"
    assert_a_tap_counts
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
      until_true { field_seen == other.tokens["field"] }
      assert_selector "#{PICTURE}[data-same=yes]"
      assert_colours_of other
      until_true { other.tokens["ink"] == hex(page.evaluate_script("getComputedStyle(document.querySelector('#{PICTURE} .names .name.shared')).color")) } # the names are of the page
      rested
      select first.title, from: "Theme"
      until_true { field_seen == first.tokens["field"] }
      assert_selector "#{PICTURE}[data-same=yes]"
      assert_colours_of first
    end
  end

  test "a picture at rest is not drawn, the pointer wakes it, and it rests again" do
    open GRAPH
    drawn
    count_drawing
    rested
    assert_equal 0, drawn_within(0.3)
    find(PICTURE).hover
    until_true { page.evaluate_script("window.drawn").positive? }
    rested
    assert_equal 0, drawn_within(0.3)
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
    settling, turning = %w[reduce no-preference].map do |wish|
      motion(wish)
      open "/search/results?q=#{WORDS}"
      watch_places
      find(".tabs a", text: "Graph").click
      drawn
      rested
      settled_in = seen_places
      click_button "Turn right"
      rested
      [ settled_in, seen_places ]
    end.transpose
    assert_equal [ 1, 1 ], [ settling.first, turning.first ], "a name is at one place from the first, and at one other after a turn"
    assert_operator settling.last, :>, 5, "the names move while it settles"
    assert_operator turning.last, :>, 5, "and while it turns"
  ensure
    motion(nil)
  end

  # The sheet is held back in the page, and the processor is slow: the library then draws before it has taken the size
  test "a picture whose style comes late, on a slow machine, is at its place from the first" do
    motion("reduce")
    open "/search/results?q=#{WORDS}"
    watch_places
    page.execute_script(<<~JS)
      const append = document.head.append.bind(document.head);
      document.head.append = (...all) => all[0].id === 'style-graph' ? setTimeout(() => append(...all), 500) : append(...all);
    JS
    slowed(8)
    find(".tabs a", text: "Graph").click
    drawn
    rested
    assert_equal 1, seen_places
  ensure
    slowed(1)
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
    def theme_now = Htmseek.registry.themes.find { it.name == page.evaluate_script("document.documentElement.dataset.theme") }

    # @return [Array<String>] the titles of the documents that are drawn, in the order of their points
    def documents = all(".graph details.drawn li", visible: :all).map { it.text(:all) }

    # Every point has the colour that the theme has for what it is
    def assert_colours_of(theme)
      colours = made[:colours].to_h
      assert_includes colours, "document"
      assert_equal theme.colours.slice(*colours.keys), colours
    end

    # Taps something shared in the picture as it is now, which narrows the search, and takes that back
    def assert_a_tap_counts
      click_button "All of it"
      rested
      point = point_at(".name.shared")
      pointer_away
      finger place_of(point)
      assert_selector ".trail .chip", count: 2
      go_back
      assert_selector ".trail .chip", count: 1
      settled
      drawn
      rested
    end

    # @return [Integer] px from the top of the window to the picture
    def frame_top = page.evaluate_script("Math.round(document.querySelector('#{PICTURE}').getBoundingClientRect().top)")

    # Keeps every place that the names of the picture have from now on, see #seen_places
    def watch_places
      page.execute_script(<<~JS)
        window.seen = new Map();
        new MutationObserver(changes => changes.forEach(({ target }) => {
          const { point, x, y } = target.dataset;
          if (x !== undefined && y !== undefined) window.seen.set(point, (window.seen.get(point) ?? new Set()).add(x + ' ' + y));
        })).observe(document.body, { subtree: true, attributes: true, attributeFilter: ['data-x', 'data-y'] });
      JS
    end

    # @return [Integer] the most places that one name had since the last look
    def seen_places = page.evaluate_script("(() => { const most = Math.max(...[...window.seen.values()].map(it => it.size)); window.seen.clear(); return most; })()")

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

    # @param times [Integer] how much slower than it is the processor seems to the page
    def slowed(times) = page.driver.browser.execute_cdp("Emulation.setCPUThrottlingRate", rate: times)

    # Presses the button of the mouse where the pointer is
    #
    # @return [true]
    def press
      page.driver.browser.action.click.perform
      true
    end
end
