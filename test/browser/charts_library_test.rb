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

  private
    # @return [Array<String>] the addresses of all that the page has fetched
    def fetched = page.evaluate_script("performance.getEntriesByType('resource').map(it => it.name)")
end
