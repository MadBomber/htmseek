require "test_helper"
require_relative "../support/browser_test"
require_relative "../support/pictured"

# The tooltips, with a real browser. The owner of the application uses a very large pointer, and a tooltip under the
# pointer's hot spot is covered by it. A tooltip of a thing of the page stands above the thing (public/js/tips/anchored.js);
# where there is no thing, on the picture of the Graph tab and on a chart, it follows the pointer and keeps clear of
# an arrow as tall as the reader said on the page Preferences (public/js/tips/following.js).
class TipsTest < BrowserTest
  include Pictured

  FOUND   = "/search/results?q=leukemia".freeze
  GRAPH   = "/search/graph?q=leukemia".freeze
  CHARTS  = "/search/charts?q=leukemia".freeze
  TIP     = "#tip".freeze
  CHIP    = ".trail .chip button".freeze # takes a part of the search away; its tooltip says so
  KEPT    = "htmseek-pointer".freeze
  WIDE    = 2.0 / 3 # an arrow is about two thirds as wide as it is tall
  LINGERS = 0.22    # seconds that a tooltip stays after the pointer has left its thing
  BAR     = "#times .columns a[data-tip]".freeze # the jobs of an hour or a day, on the page Jobs

  # What a test has the browser keep is not the next one's. Before the browser is given back: until then a page of
  # this server is open, and only such a page reaches what is kept for it
  def before_teardown
    page.execute_script("try { localStorage.removeItem(#{KEPT.to_json}) } catch (error) { /* no page of ours is open */ }") if @ready
  ensure
    super
  end

  in_each_theme "the keyboard's focus shows the tooltip of a thing above it, tied to it, and Escape takes it away" do
    open FOUND
    tab_to CHIP
    assert_selector TIP, text: "Take this away"
    assert_equal "tooltip", find(TIP)["role"]
    assert_equal "tip", find(CHIP)["aria-describedby"]
    tip, thing = box(TIP), box(CHIP)
    assert_operator tip[:bottom], :<=, thing[:top], "it stands above its thing"
    assert_in_delta 10, thing[:top] - tip[:bottom], 1, "the keyboard has no pointer to keep clear of: a gap, and no more"
    assert_inside tip
    assert_equal theme_now.tokens["raised"], hex(page.evaluate_script("getComputedStyle(document.querySelector('#{TIP}')).backgroundColor")), "in the colours of the theme"

    page.driver.browser.action.send_keys(:escape).perform
    assert_no_selector TIP
    assert_nil find(CHIP)["aria-describedby"]
  end

  test "the pointer shows it, it stays while the pointer is moved onto it, and goes when the pointer has left both" do
    open FOUND
    find(CHIP).hover
    assert_selector TIP, text: "Take this away"
    assert_equal "tip", find(CHIP)["aria-describedby"]
    assert_operator box(TIP)[:bottom], :<=, box(CHIP)[:top], "above the thing, where no pointer covers it"

    find(TIP).hover
    sleep LINGERS * 3
    assert_selector TIP, text: "Take this away"
    assert_equal "tip", find(CHIP)["aria-describedby"]

    find(".total").hover
    assert_no_selector TIP
    assert_nil find(CHIP)["aria-describedby"]
  end

  test "a tooltip takes no room in the page, and the page has no title that the browser would show under the pointer" do
    open FOUND
    before = [ box(CHIP), box(".total") ]
    find(CHIP).hover
    assert_selector TIP
    assert_equal before, [ box(CHIP), box(".total") ], "nothing moved when it came"
    assert_equal "fixed", page.evaluate_script("getComputedStyle(document.querySelector('#{TIP}')).position")
    assert_empty titled(".trail, .tabs, #rail, #bar")
    assert_equal 0, overhang
  end

  test "the name of a button that is only a sign stays its name, and is not read out twice" do
    open GRAPH
    drawn
    closer = find(".graph .zoom button", text: "+")
    assert_equal "Closer", closer["aria-label"]
    closer.hover
    assert_selector TIP, text: "Closer"
    assert_nil closer["aria-describedby"], "the tooltip says what the name says"
    assert_empty titled(".graph")
  end

  test "what is set on the page Preferences is kept by the browser, across a reload" do
    visit preferences_path
    assert_field "The height of your pointer", with: "32"
    assert_checked_field "Above the pointer"
    slide 96
    find(:radio_button, "Below the pointer's foot").click
    assert_selector "#pointer output", text: "96 px"
    assert_equal({ "size" => 96, "place" => "below" }, kept)

    visit "about:blank"
    visit preferences_path
    assert_field "The height of your pointer", with: "96"
    assert_checked_field "Below the pointer's foot"
    assert_selector "#pointer output", text: "96 px"
    assert_equal [ 64, 96 ], box("#standin").values_at(:width, :height).map(&:round), "the stand-in is as tall as the pointer is said to be"

    click_button "Back to the usual"
    assert_field "The height of your pointer", with: "32"
    assert_checked_field "Above the pointer"
    assert_equal({ "size" => 32, "place" => "above" }, kept)
    assert_empty titled("body")
  end

  test "the page Preferences has one tooltip of each kind to try, and the stand-in is where the pointer is" do
    visit preferences_path
    slide 96
    find("#follows").hover
    assert_selector FOLLOWS, text: "A tooltip that follows the pointer"
    at = pointer_now
    assert_equal at, box("#standin").values_at(:left, :top).map(&:round)
    assert_clear box(FOLLOWS), at, 96
    assert_operator box(FOLLOWS)[:bottom], :<=, at.last

    find(".tryout button").hover
    assert_selector TIP, text: "This tooltip belongs to the button"
    assert_no_selector FOLLOWS
  end

  test "a page that the server draws has its tooltips too, and one stays when Turbo draws the page again" do
    ann = User.create!(email_address: "ann@example.org", password: "long enough")
    visit new_session_path
    fill_in "Email address", with: "ann@example.org"
    fill_in "Password", with: "long enough"
    click_button "Sign in"
    assert_selector "#rail-jobs" # signed in: the rail has the pages of who may manage
    visit jobs_path
    assert_selector BAR, minimum: 2
    assert_empty titled("body")

    find(BAR, match: :first).hover
    said = find(BAR, match: :first)["data-tip"]
    assert_selector TIP, text: said
    assert_operator box(TIP)[:bottom], :<=, box(BAR)[:top], "above the bar, where no pointer covers it"
    assert_equal said, find(BAR, match: :first)["aria-label"], "the bar keeps its name"

    tab_to BAR
    assert_selector TIP, text: said
    page.execute_script("document.addEventListener('turbo:render', () => { window.drawnAgain = true; }, { once: true }); Turbo.visit(location.href, { action: 'replace' })")
    until_true { page.evaluate_script("window.drawnAgain === true") }
    assert_selector TIP, text: said
    assert_inside box(TIP)
  ensure
    ann&.destroy # nothing of this test is taken back: the server has connections of its own
  end

  %w[above below].each do |place|
    in_each_theme "the tooltip of a point of the picture is clear of a pointer 96 px tall, #{place} it" do
      keep size: 96, place: place
      open GRAPH
      drawn
      watch_pointer
      point_at ".name.shared"
      assert_selector FOLLOWS, text: "Click to narrow by it"
      tip, at = box(FOLLOWS), pointer_now
      assert_clear tip, at, 96
      assert_inside tip
      place == "above" ? assert_operator(tip[:bottom], :<=, at.last) : assert_operator(tip[:top], :>=, at.last + 96)
      assert_equal theme_now.tokens["raised"], hex(page.evaluate_script("getComputedStyle(document.querySelector('#{FOLLOWS}')).backgroundColor"))
      assert_selector ".graph .shared button", minimum: 1 # the same is said below the picture, where the keyboard comes to it
    end

    test "the tooltip of a mark of a chart is clear of a pointer 96 px tall, #{place} it, and the table says the same" do
      keep size: 96, place: place
      open CHARTS
      watch_pointer
      mark = find(".figure .plot .mark-rect path", match: :first)
      mark.hover
      assert_selector FOLLOWS
      tip, at = box(FOLLOWS), pointer_now
      assert_clear tip, at, 96
      assert_inside tip
      said = find(FOLLOWS).text
      assert_predicate said, :present?
      assert_no_selector "#vg-tooltip-element", visible: :all # Vega's own, which sits at the hot spot

      find(".total").hover
      assert_no_selector FOLLOWS
      first(".figure .tools button", text: "Table").click # for who has no mouse
      assert_selector ".figure .table table"
    end
  end

  test "at twice the size the tooltip is still all in the window and clear of the pointer" do
    keep size: 128, place: "above"
    resize(WIDE_HALF)
    open GRAPH
    drawn
    page.execute_script("document.querySelector('#{PICTURE}').scrollIntoView({ block: 'center' })")
    watch_pointer
    point_at ".name.shared"
    assert_selector FOLLOWS, text: "Click to narrow by it"
    assert_clear box(FOLLOWS), pointer_now, 128
    assert_inside box(FOLLOWS)
    find(".graph .zoom button", text: "+").hover
    assert_selector TIP, text: "Closer"
    assert_inside box(TIP)
    assert_equal 0, overhang
  end

  WIDE_HALF = [ 720, 500 ].freeze # what a window of 1440 by 1000 has at 200 %

  private
    # Comes to what the selector names with the Tab key, as a reader without a mouse does: from the stop before it,
    # so that the test does not press the key a hundred times on a page with many buttons
    def tab_to(selector)
      page.execute_script(<<~JS)
        const stops = [...document.querySelectorAll('a[href], button:not(:disabled), input, select, summary, [tabindex]:not([tabindex="-1"])')].filter(it => it.checkVisibility());
        stops[stops.indexOf(document.querySelector(#{selector.to_json})) - 1].focus();
      JS
      page.driver.browser.action.send_keys(:tab).perform
      assert page.evaluate_script("document.activeElement?.matches(#{selector.to_json}) ?? false"), "the Tab key did not come to #{selector}"
    end

    # @return [Hash{Symbol => Float}] where the first such element is in the window
    def box(selector)
      page.evaluate_script("(({ left, top, right, bottom, width, height }) => ({ left, top, right, bottom, width, height }))(document.querySelector(#{selector.to_json}).getBoundingClientRect())").transform_keys(&:to_sym)
    end

    # @return [Array<String>] the elements in there that have a title, which the browser shows under the pointer
    def titled(within)
      page.evaluate_script("[...document.querySelectorAll(#{within.to_json})].flatMap(part => [...part.querySelectorAll('[title]:not(iframe)')]).map(it => it.outerHTML.slice(0, 120))")
    end

    # The browser keeps it for the next page of this server. A page of it has to be open: the first one is
    def keep(size:, place:)
      visit preferences_path
      page.execute_script("localStorage.setItem(#{KEPT.to_json}, JSON.stringify(#{{ size:, place: }.to_json}))")
    end

    # @return [Hash] what the browser keeps
    def kept = JSON.parse(page.evaluate_script("localStorage.getItem(#{KEPT.to_json})"))

    # Moves the slider as a reader does who drags it: its value, and the word that it changed
    def slide(size)
      page.execute_script("const slider = document.getElementById('pointer-size'); slider.value = #{size}; slider.dispatchEvent(new Event('input', { bubbles: true }))")
    end

    # From now on the page says where the pointer was last
    def watch_pointer
      page.execute_script("addEventListener('mousemove', event => { if (event.isTrusted) window.pointerAt = [event.clientX, event.clientY]; }, true)")
    end

    # @return [Array(Integer, Integer)] the hot spot
    def pointer_now = page.evaluate_script("window.pointerAt ?? (() => { const at = document.getElementById('standin').getBoundingClientRect(); return [at.left, at.top]; })()").map(&:round)

    # No part of the tooltip is under an arrow of that height whose tip is at the hot spot
    def assert_clear(tip, (x, y), height)
      apart = tip[:right] <= x || tip[:left] >= x + height * WIDE || tip[:bottom] <= y || tip[:top] >= y + height
      assert apart, "the tooltip #{tip.slice(:left, :top, :right, :bottom)} is under a pointer #{height} px tall at #{x}, #{y}"
    end

    # All of it is in the window
    def assert_inside(tip)
      width, height = page.evaluate_script("[document.documentElement.clientWidth, innerHeight]")
      assert tip[:left] >= 0 && tip[:top] >= 0 && tip[:right] <= width && tip[:bottom] <= height, "the tooltip #{tip} is cut off by a window of #{width} by #{height}"
    end

    def theme_now = Htmseek.registry.themes.find { it.name == page.evaluate_script("document.documentElement.dataset.theme") }

    # @param colour [String] as the browser says it: "rgb(14, 21, 34)"
    # @return [String] "#0e1522"
    def hex(colour) = format("#%02x%02x%02x", *colour.scan(/\d+/).first(3).map(&:to_i))
end
