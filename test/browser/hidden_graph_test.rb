require "test_helper"
require_relative "../support/browser_test"
require_relative "../support/pictured"

# What a reader takes out of the picture of the Graph tab, with a real browser
class HiddenGraphTest < BrowserTest
  include Pictured

  GRAPH  = "/search/graph?q=leukemia"
  FINGER = 44 # pixels

  def switch   = first(".graph .switches button:has(.num)") # of a kind of what is shared
  def shared   = all(".graph .shared button.sug").size
  def top_of(what) = page.evaluate_script("document.querySelector(#{what.to_json}).getBoundingClientRect().top")
  def settled_picture = drawn.then { made }

  # A new picture took the place of the one before
  def until_points(number) = until_true { page.evaluate_script("Boolean(window.scene)") && made[:points] == number }

  def far_away = Math.sqrt(view_from.sum { it**2 })

  # The longest way from a point to the one nearest to it
  def to_nearest
    page.evaluate_script(<<~JS)
      (() => {
        const all = [];
        window.scene.traverse(one => { if (one.__graphObjType === 'node') all.push(one.position); });
        return Math.max(...all.map(one => Math.min(...all.filter(other => other !== one).map(other => one.distanceTo(other)))));
      })()
    JS
  end

  in_each_theme "a kind and a single thing are taken out, the documents stay, and Show all brings everything back" do
    open GRAPH
    before = settled_picture
    number = switch.find(".num").text.to_i
    assert_operator switch.native.rect.height, :>=, FINGER
    page.execute_script("arguments[0].scrollIntoView({ block: 'center' })", switch)
    place = top_of(PICTURE)

    name = switch.find(".label").text
    switch.click
    until_points before[:points] - number
    assert_operator made[:lines], :<, before[:lines]
    assert_equal "false", switch["aria-pressed"]
    assert_selector ".graph .without", text: "Hidden (1): #{name}"
    assert_equal place, top_of(PICTURE), "the picture went away from the pointer"
    assert_equal GRAPH, address

    hide = first(".graph .hiding")
    thing = hide["aria-label"][/\AHide (.*) in the graph\z/, 1]
    assert_operator hide.native.rect.height, :>=, FINGER
    hide.click
    until_points before[:points] - number - 1
    assert_selector ".graph .without", text: "Hidden (2): #{name}, #{thing}"
    assert_equal "Show #{thing} in the graph", page.evaluate_script("document.activeElement.getAttribute('aria-label')"), "the keyboard stays"

    click_button "Show all"
    until_points before[:points]
    assert_equal before[:lines], made[:lines]
  end

  test "it stays hidden in another tab and back, and another search begins with everything" do
    open GRAPH
    before = settled_picture
    switch.click
    left = before[:points] - switch.find(".num").text.to_i
    until_points left
    find(".tabs a", text: "Results").click
    settled
    find(".tabs a", text: "Graph").click
    settled
    drawn
    until_points left

    find("form.words input").fill_in(with: "children")
    click_button "Search"
    settled
    drawn
    assert_no_selector ".graph .without", text: "Hidden"
    assert_selector ".graph .switches [aria-pressed=true]"
    assert_no_selector ".graph .switches [aria-pressed=false]:has(.num)"
  end

  test "the search is a point with a question mark, says what it asks, and a click on it stays here" do
    open GRAPH
    drawn
    assert_selector "#{PICTURE} .mark:not(.off)", text: "?"
    point_at ".name.asked"
    assert_selector FOLLOWS, text: /Your search.*“leukemia”.*\d+ .* found/mi
    page.driver.browser.action.click.perform
    sleep 0.3 # the library says of a click in its next frame
    assert_equal GRAPH, address
    assert_no_selector "#drawer .drawer-body"

    click_button "Your search"
    assert_selector ".graph .without", text: "Hidden (1): Your search"
    drawn
    assert_no_selector "#{PICTURE} .name.asked"
  end

  test "documents that nothing joins any more stay near each other" do
    open GRAPH
    settled_picture
    all(".graph .switches button").size.times { |at| all(".graph .switches button")[at].click }
    until_true { page.evaluate_script("Boolean(window.scene)") && made[:lines].zero? }
    drawn
    assert_operator made[:points], :>, 1
    assert_operator to_nearest, :<, 150, "if they only pushed each other away it would be 260"
  end

  test "the wheel zooms over the picture, and the page stays where it is" do
    open GRAPH
    drawn
    keep_camera
    page.execute_script("document.querySelector('#{PICTURE}').scrollIntoView({ block: 'center' })")
    page.driver.browser.action.move_to(find(PICTURE).native).perform
    until_true { page.evaluate_script("Boolean(window.camera)") }
    before, place = far_away, top_of(PICTURE)
    page.driver.browser.action.scroll_from(Selenium::WebDriver::WheelActions::ScrollOrigin.element(find(PICTURE).native), 0, -240).perform
    until_true { far_away < before * 0.97 }
    assert_equal place, top_of(PICTURE)
  end

  test "on a phone the switches and the line fit the page" do
    resize NARROW
    open GRAPH
    drawn
    all(".graph .switches button").size.times { |at| all(".graph .switches button")[at].click }
    assert_selector ".graph .without", text: "Hidden"
    assert_equal 0, overhang
    assert_button "Show all"
  end
end
