require "test_helper"
require_relative "../support/browser_test"

# Vega with a real browser: where it comes from, when, and that it draws under the page's content security policy.
# (Whatever the console says fails a browser test, and a refused eval is said there.)
class ChartsLibraryTest < BrowserTest
  WORDS = "leukemia"
  VEGA  = %r{/assets/vega-(embed|interpreter)-\h+\.js\z}
  PLOT  = ".charts .panels > .figure .chart svg.marks"

  test "Vega comes from this server when the first chart is drawn, and not before, and draws marks" do
    open "/search/results?q=#{WORDS}"
    assert_empty fetched.grep(/vega/)
    find(".tabs a", text: "Distributions").click
    settled
    assert_selector PLOT, minimum: 1
    assert_selector "#{PLOT} .mark-rect path, #{PLOT} .mark-line path, #{PLOT} .mark-symbol path, #{PLOT} .mark-arc path, #{PLOT} .mark-area path", minimum: 1

    assert_equal %w[embed interpreter], fetched.filter_map { it[VEGA, 1] }.sort
    assert_empty fetched.reject { it.start_with?(page.server.base_url) }, "the page asks nobody else for anything"
    assert_empty fetched.grep(/3d-force-graph|float-tooltip/), "nothing of the graph is fetched for a chart"
    assert_equal "undefined", page.evaluate_script("typeof vega + typeof vegaEmbed").delete_suffix("undefined"), "Vega is a module of the page, not a global"
  end

  # Vega's own tooltip (vega-tooltip, inside the Vega-Embed file) sits at the pointer's hot spot, where a large pointer
  # covers it, and brings a style sheet of its own. A chart's tooltip is the page's (teller in public/js/charts.js), so
  # that element is never made, and the heading has the page's size whatever the library's sheet says.
  in_each_theme "a chart's tooltip is the page's and not Vega's own, and its heading has the page's size" do
    open "/search/charts?q=#{WORDS}"
    settled
    first("#{PLOT} .mark-rect path[aria-label*='Kind:']").hover

    assert_selector "body > .float-tooltip-kap .tt-title"
    assert_no_selector "#vg-tooltip-element", visible: :all
    assert_equal({ "size" => "14px", "above" => "2px", "below" => "3px", "family" => true }, page.evaluate_script(<<~JS))
      (() => { const style = getComputedStyle(document.querySelector('body > .float-tooltip-kap .tt-title'));
               return { size: style.fontSize, above: style.marginTop, below: style.marginBottom, family: style.fontFamily === getComputedStyle(document.body).fontFamily }; })()
    JS
  end

  private
    # @return [Array<String>] the addresses of all that the page has fetched
    def fetched = page.evaluate_script("performance.getEntriesByType('resource').map(it => it.name)")
end
