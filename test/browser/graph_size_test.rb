require "test_helper"
require_relative "../support/browser_test"
require_relative "../support/pictured"

# How much of a search the Graph tab draws, chosen above the picture with a real browser, which keeps it
class GraphSizeTest < BrowserTest
  include Pictured

  GRAPH     = "/search/graph"
  DOCUMENTS = ".graph .size select[aria-label$=' to draw']:first-of-type".freeze
  FINGER    = 44 # pixels
  LEAST     = 10 # the fewest that the setting graph_limit takes

  setup { Htmseek::Settings.set("core", "graph_limit", LEAST, by: "me@example.org") }

  # Before the browser is given back, see TipsTest: only a page of this server reaches what is kept for it
  def before_teardown
    page.execute_script("try { localStorage.removeItem('htmseek-graph') } catch (error) { /* no page of ours is open */ }") if @ready
    BrowserTest.instance_method(:resize).bind_call(self, WIDE) if @ready
    Htmseek::Settings.reset("core", "graph_limit")
  ensure
    super
  end

  def listed  = all(".graph details.drawn li", visible: :all).size
  def focused = page.evaluate_script("document.activeElement.getAttribute('aria-label')")
  def height  = page.evaluate_script("document.querySelector(#{DOCUMENTS.to_json}).getBoundingClientRect().height")

  in_each_theme "the first are drawn, all of them when the reader says so, and the browser keeps that" do
    open GRAPH
    drawn
    assert_equal LEAST, listed
    assert_selector ".graph .size", text: /\ADraw\s.*\sof \d+ /m
    assert_operator height, :>=, FINGER
    assert_equal 0, overhang

    find(DOCUMENTS).select("all")
    assert_selector ".graph details.drawn li", visible: :all, minimum: LEAST + 1
    drawn
    whole = listed
    assert_equal made[:points], whole + all(".graph .shared button.sug").size
    assert_equal GRAPH, address, "a link does not carry it"
    page.execute_script("window.fetch = address => { window.asked = address; return new Promise(() => {}); }") # no file is made here, see TakenGraphTest
    click_button "Download this graph"
    assert_includes page.evaluate_script("window.asked"), "/export/graph.html?documents=all"

    open "/search/results"
    open GRAPH
    drawn
    assert_equal whole, listed
    assert_equal "all", find(DOCUMENTS).value
  end

  test "the keyboard stays at the list after a choice" do
    open GRAPH
    drawn
    list = find(DOCUMENTS)
    name = list["aria-label"]
    list.send_keys("all")
    assert_selector ".graph details.drawn li", visible: :all, minimum: LEAST + 1
    until_true { focused == name }
    assert_equal name, focused
  end

  test "on a phone the sentence fits the page" do
    resize NARROW
    open GRAPH
    drawn
    assert_selector DOCUMENTS
    assert_equal 0, overhang
  end
end
