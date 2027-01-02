require "test_helper"
require "action_controller/test_case"
require_relative "../support/browser_test"
require_relative "../support/scripted_crew"

# The button "Narrow" on a phone, where the column of counts has no room beside the documents: it is at the
# same place in every tab, puts the column in the place of the tab and gives it back.
class NarrowerBrowserTest < BrowserTest
  WORDS  = "leukemia"
  TABS   = %w[results charts graph ask].freeze
  FINGER = 44 # pixels

  setup { resize NARROW }

  def narrower       = find(".narrower")
  def scrolled       = page.evaluate_script("Math.round(document.getElementById('stage').scrollTop)")
  def scroll(pixels) = page.execute_script("document.getElementById('stage').scrollTop = arguments[0]", pixels)
  def focused        = page.evaluate_script("document.activeElement.className")

  # @return [Hash] left, top, width and height of what a selector finds first, in pixels of the window
  def box(selector)
    page.evaluate_script("(it => ({ left: it.left, top: it.top, width: it.width, height: it.height }))(document.querySelector(#{selector.to_json}).getBoundingClientRect())").transform_keys(&:to_sym)
  end

  def assert_closed
    assert_selector ".narrower", text: /\ANarrow/
    assert_no_selector ".side"
    assert_selector ".tabs a", minimum: TABS.size
  end

  in_each_theme "the button is at the same place in every tab, opens the column and brings back what was there" do
    places = TABS.map do |tab|
      open "/search/#{tab}?q=#{WORDS}"
      assert_closed
      place = box(".narrower")
      assert_operator place.values_at(:width, :height).min, :>=, FINGER, tab

      narrower.click
      assert_selector ".side .column .fold summary", minimum: 1
      assert_no_selector ".tabs"
      assert_no_selector ".tab > *"
      assert_equal place, box(".narrower"), "the button of #{tab} went away from the finger"
      assert_equal 0, overhang, tab
      narrower.click
      assert_closed
      assert_selector ".tab > *"
      place
    end
    assert_equal 1, places.uniq.size, places.inspect
  end

  test "the column narrows with the reader in it, and says how many choices there are" do
    TABS.each do |tab|
      open "/search/#{tab}?q=#{WORDS}"
      narrower.click
      choice = choices(".column").first
      assert_step(to: choice.number) { choose(choice, within: ".column") }
      assert_selector ".side .column"
      narrower.click
      assert_selector ".narrower", text: "Narrow (1)", exact_text: true
      assert_match %r{\A/search/#{tab}\?}, address
      assert_selector ".tab > *"
    end
  end

  test "the button stays in sight over a long column, and closing leads back to where the reader was" do
    open "/search/results?q=#{WORDS}"
    scroll(100)
    before = scrolled
    assert_equal 100, before
    narrower.click
    unfold
    scroll(600)
    assert_operator scrolled, :>, before
    assert_in_delta box("#stage")[:top], box(".narrower")[:top], 10
    narrower.click
    assert_closed
    assert_equal before, scrolled
  end

  test "the keyboard goes into the column, and comes back to the button" do
    open "/search/graph?q=#{WORDS}"
    narrower.send_keys(:enter)
    assert_equal "side", focused
    unfold
    find(".column button[data-filter]", match: :first).send_keys(:escape)
    assert_closed
    assert_includes focused, "narrower"
  end

  test "a question that is typed stays while the search is narrowed" do
    open "/search/ask?q=#{WORDS}"
    fill_in "Your question", with: "Which of them is"
    narrower.click
    choice = choices(".column").first
    choose(choice, within: ".column")
    settled
    narrower.click
    assert_field "Your question", with: "Which of them is"
    assert_text "reads only the #{choice.number} "
  end

  test "a question that follows up an answer is in the form of the narrowed search" do
    Htmseek::Crew.model = ScriptedCrew.model(plan: { question: "What treats it?", searches: [ WORDS ] })
    open "/search/ask?q=#{WORDS}"
    fill_in "Your question", with: "What treats it?"
    click_button "Ask the crew"
    fill_in "Follow-up question", with: "And in", wait: SLOW
    narrower.click
    choose(choices(".column").first, within: ".column")
    settled
    narrower.click
    assert_field "Your question", with: "And in"
  end

  test "a picture that was drawn behind the column is as wide as the page" do
    open "/search/graph?q=#{WORDS}"
    width = box(".graph .picture")[:width]
    narrower.click
    choose(choices(".column").first, within: ".column")
    settled
    narrower.click
    assert_selector ".graph .picture"
    assert_equal width, box(".graph .picture")[:width]
  end

  test "another tab, by the rail, closes the column" do
    open "/search/results?q=#{WORDS}"
    narrower.click
    find("#rail-ask").click
    settled
    assert_closed
    assert_field "Your question"
  end

  test "a wide page has the column beside the documents, and no button" do
    resize WIDE
    TABS.each do |tab|
      open "/search/#{tab}?q=#{WORDS}"
      assert_selector ".side .column"
      assert_no_selector ".narrower"
    end
  end
end
