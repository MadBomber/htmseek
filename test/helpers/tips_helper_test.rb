require "test_helper"

class TipsHelperTest < ActionView::TestCase
  test "an element with a tooltip says it with data-tip, never with a title, and the Tab key stops at it" do
    assert_dom_equal %(<span data-tip="The whole of it" tabindex="0" class="cut">The whole…</span>), tipped(:span, "The whole of it", "The whole…", class: "cut")
    assert_dom_equal %(<i class="band done" data-tip="Knee (done)" tabindex="0"></i>), tipped(:i, "Knee (done)", class: "band done")
  end

  test "what the Tab key comes to anyway gets no stop of its own" do
    assert_dom_equal %(<a href="/jobs" aria-label="Today: 3 finished" data-tip="Today: 3 finished">x</a>), tipped(:a, "Today: 3 finished", href: "/jobs", "aria-label": "Today: 3 finished") { "x" }
    assert_dom_equal %(<button type="button" data-tip="Close (Esc)">×</button>), tipped(:button, "Close (Esc)", "×", type: "button")
    assert_dom_equal %(<span tabindex="-1" data-tip="t">x</span>), tipped(:span, "t", "x", tabindex: -1)
  end

  test "what says the same where the keyboard comes to is left out of its way" do
    assert_dom_equal %(<i class="band" data-tip="Knee (done)"></i>), tipped(:i, "Knee (done)", reach: false, class: "band")
  end

  test "the element keeps the data it has" do
    assert_dom_equal %(<a href="/x" data-turbo-action="replace" data-tip="t">x</a>), tipped(:a, "t", "x", href: "/x", data: { turbo_action: "replace" })
  end

  test "without words there is no tooltip, and nothing is added" do
    assert_dom_equal %(<span>short</span>), tipped(:span, nil, "short")
    assert_dom_equal %(<span>short</span>), tipped(:span, "", "short")
  end

  test "what the tooltip says is text: markup in it is escaped" do
    assert_includes tipped(:span, %(<b onclick="x">), "x"), %(data-tip="&lt;b onclick=&quot;x&quot;&gt;")
  end
end
