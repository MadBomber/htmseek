require "test_helper"
require_relative "../support/browser_test"
require_relative "../support/pictured"

# The graph that one reader turned and took away, opened from its file by another, who has no HTMseek
class TakenGraphTest < BrowserTest
  include Pictured

  FILE = <<~'JS'.freeze
    // The browser of the tests shall not fill a folder: what it would keep is kept here
    window.taken = null;
    URL.createObjectURL = blob => { blob.text().then(text => { window.taken = text; }); return 'blob:none'; };
    HTMLAnchorElement.prototype.click = function () { window.named = this.download; };
  JS
  # What the canvas of the sheet has: its corner, and how much of it is white and coloured
  PIXELS = <<~'JS'.freeze
    (() => {
      const sheet = document.querySelector('#paper canvas'), { data } = sheet.getContext('2d').getImageData(0, 0, sheet.width, sheet.height);
      const seen = { corner: [...data.slice(0, 4)], white: 0, coloured: 0, all: data.length / 4 };
      for (let i = 0; i < data.length; i += 4) {
        const most = Math.max(data[i], data[i + 1], data[i + 2]), least = Math.min(data[i], data[i + 1], data[i + 2]);
        if (least > 250) seen.white++;
        if (most - least > 60) seen.coloured++;
      }
      return seen;
    })()
  JS

  in_each_theme "it opens as it was turned, in the same colours, and Home brings that back" do
    sent, field = take { 2.times { click_button "Turn right" } && click_button("Closer") }
    assert_equal "#{place.slug}-graph.html", @named
    receive

    assert_equal Htmseek.registry.theme(@theme).tokens["field"], field
    assert_equal field, field_seen
    begun = view_from
    assert_near sent, standing["position"].values, 1, "the file has where the camera stood"
    assert_near from_target(sent), from_target(begun), 0.01, "from the same side; farther away where the picture is narrower"
    click_button "Turn left"
    until_true { far(begun, view_from) > 20 }
    click_button "Home: the view it was sent with"
    until_true { far(begun, view_from) < 1 }
    click_button "Turn right"
    until_true { far(begun, view_from) > 20 }
    visit "file://#{@file}"
    drawn
    keep_camera
    wake
    assert_near begun, view_from, 1, "and so does loading it again"
  end

  test "what the sender took out of the graph is not in it, and the file says so" do
    name = nil
    take do
      switch = first(".graph .switches button")
      name   = switch.find(".label").text
      switch.click
      assert_selector ".graph .without", text: name
      drawn
      keep_camera
    end
    receive

    assert_selector "aside", text: "Hidden by who sent it: #{name}."
    assert_no_selector "aside h3", text: name
    assert_equal standing["places"].size, made[:points]
  end

  test "the search is in it as a point, as it was sent" do
    take "/search/graph?q=leukemia"
    receive

    assert_selector "#{PICTURE} .mark:not(.off)", text: "?"
    assert_selector "#{PICTURE} .name.asked", text: "“leukemia”", visible: :all
    assert_selector "aside .legend", text: "What was searched for"
    page.driver.browser.execute_cdp("Page.printToPDF", preferCSSPageSize: true)
    assert_operator page.evaluate_script(PIXELS)["coloured"], :>, 0, "and it is printed"
    assert_equal standing["places"].size, made[:points]
  end

  test "a narrower window shows all that the sender saw" do
    sent, = take { click_button "Turn right" }
    resize NARROW
    receive

    assert_operator length(view_from), :>, length(sent)
    assert_equal 0, page.evaluate_script("document.documentElement.scrollWidth - document.documentElement.clientWidth")
  end

  test "a click shows what the file knows, and nothing is asked of anybody" do
    take
    receive
    title = first("aside ul button").text
    first("aside ul button").click
    assert_selector ".card h2", text: title
    assert_selector ".card h3", text: "It shares"
    first(".card ul button").click
    assert_selector ".card p", text: "that have it: "
    click_button "Back to the lists"
    assert_no_selector ".card"
    assert_equal [], page.evaluate_script("performance.getEntriesByType('resource').map(it => it.name).filter(it => !/^(data|blob):/.test(it))")
  end

  test "it is printed light on white, and the screen stays as it was" do
    take
    receive
    before = view_from
    page.driver.browser.execute_cdp("Page.printToPDF", preferCSSPageSize: true)
    seen = page.evaluate_script(PIXELS)

    assert_equal [ 255, 255, 255, 255 ], seen["corner"]
    assert_operator seen["white"], :>, seen["all"] / 2
    assert_operator seen["coloured"], :>, 0, "nothing of the graph is on it"
    assert_equal before, view_from
    wake
    assert_equal Htmseek::Core::DARK.tokens["field"], field_seen
    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", media: "print")
    assert_selector "#paper h1", text: place.name
    assert_selector "#paper ol li", minimum: 2
    assert_no_selector "aside"
  ensure
    page.driver.browser.execute_cdp("Emulation.setEmulatedMedia", media: "")
  end

  private
    # Takes the graph of the tab away, after the block has turned it
    #
    # @return [Array] where the camera stood, and the colour of the field
    def take(graph = "/search/graph")
      open graph
      drawn
      keep_camera
      yield if block_given?
      sleep 0.6 # the camera has arrived
      wake
      stood = view_from
      field = field_seen
      page.execute_script(FILE)
      click_button "Download this graph"
      assert_selector ".download [role=status]", text: "among your downloads"
      until_true { page.evaluate_script("window.taken !== null") }
      @named = page.evaluate_script("window.named")
      @file  = File.join(@folder, "graph.html")
      File.write(@file, page.evaluate_script("window.taken"))
      [ stood, field ]
    end

    def receive
      visit "file://#{@file}"
      drawn
      keep_camera
      wake
    end

    # A frame is drawn, which tells where the camera is
    def wake
      page.execute_script("window.camera = null; document.querySelector('#{PICTURE}').dispatchEvent(new PointerEvent('pointermove', { bubbles: true }))")
      until_true { page.evaluate_script("Boolean(window.camera)") }
    end

    # @return [Hash] how the picture stood when it was taken away
    def standing = JSON.parse(File.read(@file)[%r{id="kept">(.*?)</script>}, 1])["standing"]

    # @return [Array<Float>] which way a camera at this place is from what it looks at, of length 1
    def from_target(place)
      way = place.zip(standing["target"].values).map { |a, b| a - b }
      way.map { it / length(way) }
    end

    def length(place)         = Math.sqrt(place.sum { it**2 })
    def far(one, other)       = length(one.zip(other).map { |a, b| a - b })
    def assert_near(one, two, by, why) = assert_operator(far(one, two), :<, by, "#{why}: #{one} and #{two}")
end
