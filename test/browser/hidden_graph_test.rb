require "test_helper"
require_relative "../support/browser_test"
require_relative "../support/pictured"

# What a reader takes out of the picture of the Graph tab, with a real browser
class HiddenGraphTest < BrowserTest
  include Pictured

  GRAPH  = "/search/graph?q=leukemia"
  FINGER = 44 # pixels

  def switch   = first(".graph .switches button")
  def shared   = all(".graph .shared button.sug").size
  def top_of(what) = page.evaluate_script("document.querySelector(#{what.to_json}).getBoundingClientRect().top")
  def settled_picture = drawn.then { made }

  # A new picture took the place of the one before
  def until_points(number) = until_true { page.evaluate_script("Boolean(window.scene)") && made[:points] == number }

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
    assert_no_selector ".graph .switches [aria-pressed=false]"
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
