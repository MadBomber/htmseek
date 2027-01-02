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
  BROAD   = 2.0 / 3 # an arrow is about two thirds as wide as it is tall
  LINGERS = 0.22    # seconds that a tooltip stays after the pointer has left its thing
  BAR     = "#times .columns a[data-tip]".freeze # the jobs of an hour or a day, on the page Jobs

  # What a test has the browser keep is not the next one's. Before the browser is given back: until then a page of
  # this server is open, and only such a page reaches what is kept for it
  def before_teardown
    page.execute_script("try { localStorage.removeItem(#{KEPT.to_json}) } catch (error) { /* no page of ours is open */ }") if @ready
    BrowserTest.instance_method(:resize).bind_call(self, WIDE) if @resized
  ensure
    super
  end

  in_each_theme "the keyboard's focus shows the tooltip of a thing above it, tied to it, and Escape takes it away" do
    open FOUND
    tab_to CHIP
    assert_selector TIP, text: "Take this away"
    assert_equal "tooltip", find(TIP)["role"]
    tip, thing = box(TIP), box(CHIP)
    assert_operator tip[:bottom], :<=, thing[:top], "it stands above its thing"
    assert_in_delta 10, thing[:top] - tip[:bottom], 1, "the keyboard has no pointer to keep clear of: a gap, and no more"
    assert_inside tip
    assert_equal theme_now.tokens["raised"], hex(page.evaluate_script("getComputedStyle(document.querySelector('#{TIP}')).backgroundColor")), "in the colours of the theme"

    page.driver.browser.action.send_keys(:escape).perform
    assert_no_selector TIP
  end

  test "the tooltip is tied to its thing while it shows, and no longer" do
    visit preferences_path
    assert_nil find(TRY)["aria-describedby"]
    tab_to TRY
    assert_selector TIP, text: "This tooltip belongs to the button"
    assert_equal "tip", find(TRY)["aria-describedby"]
    assert_equal find(TIP).text, described(TRY)
    page.driver.browser.action.send_keys(:escape).perform
    assert_no_selector TIP
    assert_nil find(TRY)["aria-describedby"]

    find(TRY).hover
    assert_selector TIP
    assert_equal "tip", find(TRY)["aria-describedby"]
    find("h1").hover
    assert_no_selector TIP
    assert_nil find(TRY)["aria-describedby"]
  end

  test "what a control will do describes it all the time, not only while its tooltip shows" do
    open FOUND
    assert_no_selector TIP
    assert_equal "Take this away", described(CHIP), "a screen reader that reads the page has it without any tooltip"
    assert_match(/Click to narrow by it\z/, described(".marks .sug"))
    find(CHIP).hover
    assert_selector TIP, text: "Take this away"
    assert_equal "Take this away", described(CHIP), "and it is not said twice while the tooltip shows"
    assert_no_match(/\btip\b/, find(CHIP)["aria-describedby"])
    find(".total").hover
    assert_no_selector TIP
    assert_equal "Take this away", described(CHIP)
    assert_equal 1, page.evaluate_script("document.querySelectorAll('#tips-said').length")
  end

  test "the pointer shows it, it stays while the pointer is moved onto it, and goes when the pointer has left both" do
    open FOUND
    find(CHIP).hover
    assert_selector TIP, text: "Take this away"
    assert_operator box(TIP)[:bottom], :<=, box(CHIP)[:top], "above the thing, where no pointer covers it"

    find(TIP).hover
    sleep LINGERS * 3
    assert_selector TIP, text: "Take this away"

    find(".total").hover
    assert_no_selector TIP
  end

  test "a tooltip under the foot of a large pointer can be moved onto, however slowly, and goes at once when the pointer goes elsewhere" do
    keep size: 160, place: "above"
    open FOUND
    probe left: 300, top: 20, tip: "A tooltip under the pointer's foot"
    move_to 320, 30
    assert_selector TIP, text: "A tooltip under the pointer's foot"
    thing, tip = box("#probe"), box(TIP)
    assert_operator tip[:top], :>=, thing[:bottom] + 160, "below, under the foot of a pointer anywhere on the thing"

    # down the way between the two, far slower than the tooltip would wait for a pointer that had left
    way = (thing[:bottom].ceil + 10..tip[:top].floor - 5).step(40).to_a
    assert_operator way.size, :>=, 4
    way.each do |y|
      move_to 330, y
      sleep LINGERS * 1.5
      assert_selector TIP, text: "A tooltip under the pointer's foot", wait: 0
    end
    move_to tip[:left] + 20, tip[:top] + 10
    sleep LINGERS * 2
    assert_selector TIP, text: "A tooltip under the pointer's foot", wait: 0

    # elsewhere it is not waited for again and again: it is gone though the pointer never rests
    move_to 900, 400
    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    (0..8).each { |n| move_to(900 + n * 8, 400) }
    sleep 0.05 while Process.clock_gettime(Process::CLOCK_MONOTONIC) - started < LINGERS * 2 && move_to(950 + rand(40), 420)
    assert_no_selector TIP, wait: 0.3
  end

  test "another thing on the way to the tooltip does not take the tooltip away, unless the pointer rests on it" do
    keep size: 160, place: "above"
    open FOUND
    probe left: 300, top: 20, tip: "The first"
    probe left: 300, top: 110, tip: "The second", id: "other"
    move_to 320, 30
    assert_selector TIP, text: "The first"
    move_to 320, 120 # across the second thing, on the way down
    sleep 0.1
    move_to 320, 170
    assert_selector TIP, text: "The first", wait: 0
    move_to 320, 120
    assert_selector TIP, text: "The second" # the pointer rests on it
  end

  test "what fits nowhere as it is, is made to fit beside the pointer's reach, in a window of 720 by 450 with a pointer of 128" do
    keep size: 128, place: "above"
    resize HALF
    open FOUND
    probe left: 200, top: 120, tip: "A card of a citation. " * 150, wide: true # 400 px wide and taller than any room
    move_to 215, 128
    assert_selector TIP, text: "A card of a citation."
    tip, thing = box(TIP), box("#probe")
    assert_inside tip
    assert_clear tip, [ 215, 128 ], 128
    [ [ thing[:left], thing[:top] ], [ thing[:right], thing[:bottom] ] ].each { assert_clear tip, it, 128 } # wherever on the thing the pointer is
    refute overlap?(tip, thing), "and it does not cover its thing"
    assert_operator tip[:width], :<, 400, "narrower than it would be"
    assert page.evaluate_script("(tip => tip.scrollHeight > tip.clientHeight && getComputedStyle(tip).overflowY === 'auto')(document.querySelector('#tip'))"), "what does not fit is scrolled inside it"
    assert_equal 0, overhang
  end

  test "the tooltip that follows is made to fit too, and is never under a pointer of 160 in a window of 720 by 450" do
    keep size: 160, place: "above"
    resize HALF
    open FOUND
    page.execute_script("import('/js/tips.js').then(tips => tips.follow({ kind: 'An example', title: 'A tooltip that follows', lines: Array(7).fill('A line that makes it some 150 px tall and 300 wide, more or less.') }))")
    [ [ 294, 126 ], [ 20, 20 ], [ 690, 20 ], [ 690, 430 ], [ 20, 430 ], [ 360, 225 ], [ 400, 100 ], [ 300, 330 ] ].each do |at|
      move_to(*at)
      assert_selector FOLLOWS, text: "A tooltip that follows"
      until_true { clear?(box(FOLLOWS), at, 160) } # the library places it at the next frame
      assert_clear box(FOLLOWS), at, 160
      assert_inside box(FOLLOWS)
    end
  end

  test "the tooltip goes with its thing when the page is scrolled" do
    open FOUND
    mark = all(".marks .sug", minimum: 8)[7]
    mark.hover
    assert_selector TIP, text: "Click to narrow by it"
    before = box(TIP)
    page.execute_script("document.getElementById('stage').scrollBy(0, 60); scrollBy(0, 60)")
    until_true { (box(TIP)[:top] - (before[:top] - 60)).abs < 1 }
    thing = page.evaluate_script("(({ left, top }) => ({ left, top }))(document.querySelectorAll('.marks .sug')[7].getBoundingClientRect())")
    assert_in_delta 10, thing["top"] - box(TIP)[:bottom], 1, "a gap above its thing still"
    assert_in_delta thing["left"], box(TIP)[:left], 1
  end

  test "a thing that is scrolled out of what it scrolls in, or hidden where it is, has no tooltip" do
    open FOUND
    page.execute_script(<<~JS)
      const holder = Object.assign(document.createElement('div'), { id: 'holder' });
      Object.assign(holder.style, { position: 'fixed', left: '300px', top: '300px', width: '300px', height: '120px', overflow: 'auto', zIndex: 50, background: 'var(--field)' });
      const tall = document.createElement('div');
      tall.style.height = '900px';
      holder.append(tall);
      document.body.append(holder);
    JS
    probe left: 20, top: 40, tip: "In a box that scrolls", within: "#holder"
    move_to 340, 350
    assert_selector TIP, text: "In a box that scrolls"
    assert_equal "tip", find("#probe")["aria-describedby"]

    page.execute_script("document.getElementById('holder').scrollTop = 200")
    assert_no_selector TIP
    assert_nil find("#probe", visible: :all)["aria-describedby"]
    assert page.evaluate_script("(at => at.top > 0 && at.bottom < innerHeight)(document.getElementById('probe').getBoundingClientRect())"), "it is still in the window, only cut off by its box"

    page.execute_script("document.getElementById('holder').scrollTop = 0")
    move_to 500, 600
    move_to 340, 350
    assert_selector TIP, text: "In a box that scrolls"
    page.execute_script("document.getElementById('holder').hidden = true")
    assert_no_selector TIP
    assert_nil find("#probe", visible: :all)["aria-describedby"]
  end

  test "Escape takes the tooltip that follows away too, and where one kind shows the other goes" do
    visit preferences_path
    find("#follows").hover
    assert_selector FOLLOWS, text: "A tooltip that follows the pointer"
    page.driver.browser.action.send_keys(:escape).perform
    assert_no_selector FOLLOWS

    find("h1").hover
    find("#follows").hover
    assert_selector FOLLOWS, text: "A tooltip that follows the pointer"
    tab_to TRY # the pointer rests where it is; the keyboard brings the other kind
    assert_selector TIP, text: "This tooltip belongs to the button"
    assert_no_selector FOLLOWS

    find("h1").hover
    find("#follows").hover
    assert_selector FOLLOWS, text: "A tooltip that follows the pointer"
    assert_no_selector TIP
    assert_nil find(TRY)["aria-describedby"]
  end

  test "a page that Turbo kept and shows again has one tooltip, with what it says now" do
    visit preferences_path
    find("#follows").hover
    assert_selector FOLLOWS
    find(TRY).hover
    assert_selector TIP, text: "This tooltip belongs to the button"
    page.execute_script("Turbo.visit(#{new_session_path.to_json})") # while the tooltip shows: the copy Turbo keeps is taken now
    assert_selector "h1", text: "Sign in"
    assert_no_selector TIP
    find("h1").hover # away from where the button will be again
    page.go_back
    assert_selector "h1", text: "Preferences"
    assert_equal [ 0, 0 ], page.evaluate_script("[document.querySelectorAll('[id=tip]').length, document.querySelectorAll('.float-tooltip-kap').length]"), "the copy has no tooltip in it"
    assert_nil find(TRY)["aria-describedby"]

    find("h1").hover
    find(TRY).hover
    assert_selector TIP, text: "This tooltip belongs to the button"
    assert_equal 1, page.evaluate_script("document.querySelectorAll('[id=tip]').length")
    assert_equal find(TIP).text, described(TRY), "aria-describedby finds the one that shows"

    # a copy that did come back with the page is taken out when the next tooltip shows
    find("h1").hover
    assert_no_selector TIP
    page.execute_script("const stale = Object.assign(document.createElement('div'), { id: 'tip', textContent: 'What it said before' }); document.body.prepend(stale)")
    find(TRY).hover
    assert_selector TIP, text: "This tooltip belongs to the button"
    assert_equal 1, page.evaluate_script("document.querySelectorAll('[id=tip]').length")
    assert_equal find(TIP).text, described(TRY)

    # and the one that follows is made anew for the body that Turbo put in
    page.execute_script("import('/js/tips.js').then(tips => tips.follow('It follows again'))")
    move_to 500, 300
    assert_selector FOLLOWS, text: "It follows again"
    assert_equal 1, page.evaluate_script("document.querySelectorAll('.float-tooltip-kap').length")
  end

  test "the height is kept in pixels of the screen: set at 200 %, the same pointer is twice the number at 100 %" do
    visit preferences_path
    zoom 2
    visit preferences_path
    assert_equal 2, page.evaluate_script("devicePixelRatio")
    slide 80
    find(:radio_button, "Below the pointer's foot").click
    assert_selector "#pointer output", text: "80 px"
    assert_equal({ "device" => 160, "place" => "below" }, kept)
    assert_equal 80, box("#standin")[:height].round

    zoom 1
    assert_selector "#pointer output", text: "160 px" # the page hears of the zoom, without a reload
    until_true { box("#standin")[:height].round == 160 }
    assert_equal({ "device" => 160, "place" => "below" }, kept)
    visit preferences_path
    assert_selector "#pointer output", text: "160 px"
    assert_field "The height of your pointer", with: "160"
    probe left: 300, top: 20, tip: "Under the pointer's foot"
    move_to 320, 30
    assert_selector TIP, text: "Under the pointer's foot"
    assert_operator box(TIP)[:top], :>=, box("#probe")[:bottom] + 160, "under the foot of the pointer as tall as it is at this zoom, not as the number was when it was set"
    assert_selector "#pointer-unit", text: "kept in pixels of the screen"
  end

  test "a height that an earlier version kept in CSS pixels is taken over, in pixels of the screen" do
    keep size: 96, place: "below"
    visit preferences_path
    assert_selector "#pointer output", text: "96 px"
    assert_equal({ "device" => 96, "place" => "below" }, kept)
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
    assert_empty nested_stops, "nothing that the Tab key stops at stands in a link or a button"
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
    assert_empty nested_stops
  end

  test "what is set on the page Preferences is kept by the browser, across a reload" do
    visit preferences_path
    assert_field "The height of your pointer", with: "32"
    assert_checked_field "Above the pointer"
    slide 96
    find(:radio_button, "Below the pointer's foot").click
    assert_selector "#pointer output", text: "96 px"
    assert_equal({ "device" => 96, "place" => "below" }, kept)

    visit "about:blank"
    visit preferences_path
    assert_field "The height of your pointer", with: "96"
    assert_checked_field "Below the pointer's foot"
    assert_selector "#pointer output", text: "96 px"
    assert_equal [ 64, 96 ], box("#standin").values_at(:width, :height).map(&:round), "the stand-in is as tall as the pointer is said to be"

    click_button "Back to the usual"
    assert_field "The height of your pointer", with: "32"
    assert_checked_field "Above the pointer"
    assert_equal({ "device" => nil, "place" => "above" }, kept)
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

    find(TRY).hover
    assert_selector TIP, text: "This tooltip belongs to the button"
    assert_no_selector FOLLOWS
  end

  test "the page Preferences works when the reader comes back to it, and listens no longer once it is left" do
    visit preferences_path
    page.execute_script("window.same = true; Turbo.visit(#{new_session_path.to_json})")
    assert_selector "h1", text: "Sign in"
    assert_equal true, page.evaluate_script("window.same"), "Turbo drew it into the same window"
    move_to 300, 300
    go_back
    assert_selector "#pointer output", text: "32 px"
    slide 96
    assert_selector "#pointer output", text: "96 px"
    move_to 400, 300
    assert_equal [ 400, 300 ], box("#standin").values_at(:left, :top).map(&:round)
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
      page.execute_script("document.querySelector('#{PICTURE}').scrollIntoView()") # there is room below each point
      watch_pointer
      point_at ".name.shared"
      assert_selector FOLLOWS, text: "Click to narrow by it"
      tip, at = box(FOLLOWS), pointer_now
      assert_clear tip, at, 96
      assert_inside tip
      place == "above" ? assert_operator(tip[:bottom], :<=, at.last) : assert_operator(tip[:top], :>=, at.last + 96)
      assert_equal theme_now.tokens["raised"], hex(page.evaluate_script("getComputedStyle(document.querySelector('#{FOLLOWS}')).backgroundColor"))
      assert_selector ".graph .shared button.sug", minimum: 1 # the same is said below the picture, where the keyboard comes to it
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
  HALF      = [ 720, 450 ].freeze # and one of 1440 by 900
  TRY       = ".tryout button".freeze # the button of the page Preferences that has a tooltip to try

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

    # The window, as it is when the page is zoomed: twice the ratio is half as many CSS pixels
    def zoom(ratio)
      @resized = true
      page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width: (WIDE.first / ratio).round, height: (900 / ratio).round, deviceScaleFactor: ratio, mobile: false)
    end

    def resize(size)
      @resized = size != WIDE
      super
    end

    # A button with a tooltip, where the test needs one: at a place of the window, or in a box
    def probe(left:, top:, tip:, wide: false, id: "probe", within: "body")
      page.execute_script(<<~JS)
        window.probed = false;
        import('/js/tips.js').then(({ tipped }) => {
          const button = Object.assign(document.createElement('button'), { id: #{id.to_json}, type: 'button', textContent: 'A thing' });
          Object.assign(button.style, { position: #{(within == "body" ? "fixed" : "absolute").to_json}, left: '#{left}px', top: '#{top}px', zIndex: 55 });
          const text = #{tip.to_json};
          document.querySelector(#{within.to_json}).append(#{wide} ? tipped(button, () => Object.assign(document.createElement('div'), { textContent: text }), { wide: true }) : tipped(button, text));
          window.probed = true;
        });
      JS
      until_true { page.evaluate_script("window.probed === true") }
    end

    # Moves the pointer's hot spot to a place of the window
    def move_to(x, y) = page.driver.browser.action.move_to_location(x.round, y.round).perform || true

    # @return [String] what the elements say that aria-describedby of the first such element names
    def described(selector)
      page.evaluate_script("(document.querySelector(#{selector.to_json}).getAttribute('aria-describedby') ?? '').split(/\\s+/).filter(Boolean).map(id => document.getElementById(id)?.textContent ?? '?').join(' ')")
    end

    # @return [Array<String>] what the Tab key stops at inside a link or a button, as the page is now
    def nested_stops
      stops = "a[href], button, input:not([type=hidden]), select, textarea, summary, [tabindex]:not([tabindex='-1'])"
      page.evaluate_script("[...document.querySelectorAll(`:is(a[href], button) :is(#{stops})`)].map(it => it.outerHTML.slice(0, 120))")
    end

    def overlap?(one, other) = one[:left] < other[:right] && other[:left] < one[:right] && one[:top] < other[:bottom] && other[:top] < one[:bottom]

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
    def clear?(tip, (x, y), height) = tip[:right] <= x || tip[:left] >= x + height * BROAD || tip[:bottom] <= y || tip[:top] >= y + height

    def assert_clear(tip, at, height)
      x, y = at
      assert clear?(tip, at, height), "the tooltip #{tip.slice(:left, :top, :right, :bottom)} is under a pointer #{height} px tall at #{x}, #{y}"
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
