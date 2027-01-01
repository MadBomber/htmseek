require "test_helper"
require_relative "../support/browser_test"
require_relative "../support/scripted_crew"

# What a tooltip says, for who has no mouse: a keyboard, a finger, a screen reader. And what a finger needs: every
# entry of the rail on the screen, and a tooltip where it taps.
class WithoutMouseTest < BrowserTest
  FOLLOWS  = "body > .float-tooltip-kap".freeze
  TIP      = "#tip".freeze
  QUESTION = "What treats leukemia?".freeze
  LOW      = [ 390, 400 ].freeze # as a window that is zoomed far into
  BAR  = ".near .chart .mark-rect.layer_0_marks path".freeze
  # The mark that stands for something, in the chart of an answer
  MARK = ".figures .chart .mark-rect path, .figures .chart .mark-symbol path".freeze

  teardown { User.where(email_address: "reader@example.org").destroy_all } # the server has connections of its own

  test "the chart of Health has its numbers as a table, which the keyboard opens" do
    sign_in
    open "/memory/health"
    summary = find(".near details.numbers summary", wait: SLOW)
    assert_no_selector ".near table"
    summary.send_keys(:enter)
    assert_selector ".near .numbers thead th", text: "Distance"
    memories = all(".near .numbers tbody td.num").sum { it.text.to_i }
    assert_operator memories, :>, 0
    assert_equal all(".near .chart .mark-rect.layer_0_marks path").size, all(".near .numbers tbody tr").size, "one line for each bar"
    assert_equal "The numbers as a table, #{all(".near .numbers tbody tr").size} rows", summary.text, "the box shows some of them only"
    assert_lit ".near .numbers .table"
    from = all(".near .numbers tbody td:first-child").map { it.text.to_f }
    assert_equal from.sort, from
    assert_operator summary.native.size.height, :>=, 44, "as tall as a finger"
  end

  test "the chart of an answer has its numbers as a table, and a line of it narrows as the click on its mark does" do
    answer_with_chart
    find(".figures details.numbers summary").send_keys(:enter)
    assert_selector ".figures .numbers thead th", text: "Year"
    year = first(".figures .numbers tbody button")
    assert_equal 1, all(".figures .numbers tbody tr").map { it.native.size.height }.uniq.size, "a row with a button is as tall as one without"
    assert_step(to: year.find(:xpath, "../../td[2]").text.to_i) { year.send_keys(:enter) }
  end

  test "what each robot of the crew does stands beside the picture, and not in its tooltip only" do
    answer_with_chart
    find("details.work summary").click
    assert_selector ".trace li[data-robot=planner] .does", text: "turns the question into searches"
  end

  test "a tooltip that a finger brings is where the finger is, above it, and not where the mouse was last" do
    sign_in
    open "/memory/health"
    assert_selector BAR, minimum: 1, wait: SLOW
    find(".near h3").hover
    page.execute_script("document.querySelector(#{BAR.to_json}).scrollIntoView({ block: 'center' })")
    x, y = page.evaluate_script("(it => [it.left + it.width / 2, it.top + it.height / 2])(document.querySelector(#{BAR.to_json}).getBoundingClientRect())")
    touch "touchStart", x, y
    assert_selector FOLLOWS
    until_true { box(FOLLOWS)["bottom"].between?(y - 40, y) }
    assert_operator box(FOLLOWS)["left"], :<=, x + 1
    assert_operator box(FOLLOWS)["right"], :>=, x - 1
    touch "touchEnd"
    sleep 0.3
    assert_selector FOLLOWS, wait: 0 # it can be read when the finger is lifted
    assert_selector "#{FOLLOWS} .tt-pair b"

    at = box(".near h3")
    touch "touchStart", at["left"] + 5, at["top"] + 5
    assert_no_selector FOLLOWS
    touch "touchEnd"
  end

  test "a tooltip in a modal dialog is in the dialog, and can be moved onto" do
    open "/search/results?q=leukemia"
    page.execute_script(<<~JS)
      const dialog = document.body.appendChild(document.createElement('dialog'));
      dialog.innerHTML = '<p style="padding: 120px"><button data-tip="A tooltip in a dialog">Here</button></p>';
      dialog.showModal();
    JS
    find("dialog button").hover
    assert_selector "dialog > #{TIP}", text: "A tooltip in a dialog"
    find(TIP).hover
    sleep 0.5 # longer than a tooltip lingers that the pointer is not on
    assert_selector TIP, text: "A tooltip in a dialog", wait: 0
    page.execute_script("document.querySelector('dialog').remove()")
    find(".trail .chip button", match: :first).hover
    assert_selector "body > #{TIP}"
  end

  test "the documents of a source are a list too, which stays open when the page is drawn again" do
    sign_in
    with_documents("A book about hostas", "A book about slugs") do |source|
      visit collection_source_path(place, source)
      find("details.listed summary").send_keys(:enter)
      assert_selector ".listed summary", text: "The same as a list, 2 documents"
      assert_selector ".listed li", text: "A book about slugs"
      assert_lit ".listed ol"
      page.execute_script("document.addEventListener('turbo:render', () => { window.drawnAgain = true; }, { once: true }); Turbo.visit(location.href, { action: 'replace' })")
      until_true { page.evaluate_script("window.drawnAgain === true") }
      assert_selector ".listed li", text: "A book about slugs", wait: 0
    end
  end

  test "on a phone every entry of the rail is on the screen, as large as a finger" do
    sign_in
    resize NARROW
    open "/search/results?q=leukemia"
    assert_equal [], off_screen
    all("#rail a.view").each { |entry| entry.native.size.then { |it| assert_operator [ it.width, it.height ].min, :>=, 44, entry.text } }
    assert_operator box("#stage")["bottom"], :<=, box("#rail")["top"] + 1
    find("#rail-preferences").click
    assert_selector "#pointer"
    assert_equal [], off_screen
    assert_equal 0, overhang
  end

  test "the drawer of a phone ends where the rail begins" do
    sign_in
    resize NARROW
    open "/search/graph?q=leukemia"
    find(".graph details.drawn summary").click
    first(".graph details.drawn li button").click
    assert_selector "#drawer .drawer-body h2"
    assert_in_delta box("#rail")["top"], box("#drawer")["bottom"], 1
    assert_in_delta box("#bar")["bottom"], box("#drawer")["top"], 1
  end

  test "in a low window the rail is one line, and its edge is lit where more follows" do
    sign_in
    resize LOW
    open "/search/results?q=leukemia"
    assert_operator box("#rail")["height"], :<, 70
    assert_operator page.evaluate_script("(it => it.scrollWidth - it.clientWidth)(document.getElementById('rail'))"), :>, 0
    assert_lit "#rail"
  end

  private
    def sign_in
      User.create!(email_address: "reader@example.org", password: "long enough", admin: true)
      visit new_session_path
      fill_in "email_address", with: "reader@example.org"
      fill_in "password", with: "long enough"
      click_button "Sign in"
      assert_selector "#rail-memory"
    end

    # A source with documents of these titles. The server has connections of its own, so the test takes them away again
    def with_documents(*titles)
      source = Source.create(collection_id: place.id, kind: "shelf", name: "Shelf", where: "main", every_hours: 24, limit: 50, own_settings: {})
      rows = titles.each_with_index.map { |title, at| { collection_id: place.id, kind: "shelf", key: "mouse-#{at}", title:, created_at: Time.current, updated_at: Time.current } }
      ids  = HTM.db[:htmseek_documents].multi_insert(rows, return: :primary_key)
      HTM.db[:htmseek_listings].multi_insert(ids.map { { source_id: source.id, document_id: it, last_seen_at: Time.current } })
      yield source
    ensure
      HTM.db[:htmseek_listings].where(document_id: ids).delete if ids
      HTM.db[:htmseek_documents].where(id: ids).delete if ids
      source&.delete
    end

    def answer_with_chart
      Htmseek::Crew.model = ScriptedCrew.model(plan: { question: QUESTION, searches: [ "leukemia" ], chart: true }, chart: { shows: "articles_by_year", about: "" }, text: "One year has the most [chart 1].")
      open "/search/ask?q=leukemia"
      fill_in "Your question", with: QUESTION
      click_button "Ask the crew"
      assert_selector "article.findings[data-state=answered]", wait: SLOW
      assert_selector MARK, wait: SLOW
    end

    def touch(type, *at)
      points = at.empty? ? [] : [ { x: at.first, y: at.last } ]
      page.driver.browser.execute_cdp("Input.dispatchTouchEvent", type:, touchPoints: points)
    end

    # @return [Hash{String => Float}] where the first such element is in the window
    def box(selector) = page.evaluate_script("(it => ({ left: it.left, top: it.top, right: it.right, bottom: it.bottom, height: it.height }))(document.querySelector(#{selector.to_json}).getBoundingClientRect())")

    # Its edge says that more follows
    def assert_lit(selector) = assert_includes(page.evaluate_script("getComputedStyle(document.querySelector(#{selector.to_json})).backgroundAttachment"), "local")

    # @return [Array<String>] the entries of the rail that are not wholly in the window
    def off_screen
      page.evaluate_script("[...document.querySelectorAll('#rail a.view, #rail select')].filter(it => { const at = it.getBoundingClientRect(); return at.left < 0 || at.top < 0 || at.right > innerWidth + 1 || at.bottom > innerHeight + 1; }).map(it => it.id || it.name)")
    end
end
