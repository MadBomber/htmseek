require "test_helper"
require_relative "../support/browser_test"

# The sections of the column: closed at first, opened one by one, and as the reader left them after each step
class FoldsTest < BrowserTest
  FOUND  = "/search/results?q=leukemia"
  FINGER = 44 # pixels

  def opened = all(".side .fold[open]").map { it["data-of"] }
  def height = page.evaluate_script("Math.min(...[...document.querySelectorAll('.side .fold summary')].map(it => it.getBoundingClientRect().height))")

  in_each_theme "all sections are closed at first, and each says what it is" do
    open FOUND, folded: true
    assert_selector ".side .fold summary h3", minimum: 2
    assert_empty opened
    assert_no_selector ".side button[data-filter]"
    assert_operator height, :>=, FINGER
  end

  test "a section that was opened stays open when the search changes, and says how many are chosen" do
    open FOUND, folded: true
    choice  = choices(".column").first
    section = find(".column button[data-filter=#{choice.filter.to_json}]").ancestor(".fold")["data-of"]
    open FOUND, folded: true
    assert_empty opened, "a page that is opened anew has them closed"

    find(".fold[data-of=#{section.to_json}] > summary").click
    assert_equal [ section ], opened
    assert_step(to: choice.number) { find(".fold[data-of=#{section.to_json}] button[data-filter=#{choice.filter.to_json}]").click }
    assert_equal [ section ], opened
    assert_selector ".fold[data-of=#{section.to_json}] .chosen", text: "1 chosen"

    find(".fold[data-of=#{section.to_json}] > summary").click
    assert_empty opened
    assert_selector ".chosen", text: "1 chosen"
  end

  test "the keyboard opens a section" do
    open FOUND, folded: true
    find(".fold summary", match: :first).send_keys(:enter)
    assert_equal 1, opened.size
  end
end
