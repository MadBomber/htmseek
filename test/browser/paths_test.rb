require "test_helper"
require "action_controller/test_case"
require_relative "../support/browser_test"
require_relative "../support/pictured"
require_relative "../support/scripted_crew"

# The four ways a reader goes, search, narrow, graph and ask, with a real browser. What holds on each of
# them: the number at a choice is what there is after it, and one step back undoes one step
class PathsTest < BrowserTest
  include Pictured

  WORDS   = "leukemia"
  FOUND   = "/search/results?q=#{WORDS}"
  MOST    = 4  # choices of a list that are tried: the first ones, and the last
  TABS    = %w[results charts graph ask].freeze
  QUESTION = "What treats leukemia?"

  # Some from the top and the last one, where counts are equal and the list is cut
  def tried(all) = [ *all.first(MOST - 1), all.last ].uniq

  in_each_theme "words on the start page find documents, and each step narrows them and can be undone" do
    open
    fill_in "Words", with: WORDS
    click_button "Search"
    settled
    assert_equal FOUND, address
    assert_selector ".hits .hit", minimum: 1
    assert_selector ".hits mark", text: /#{WORDS}/i, minimum: 1

    tried(choices(".column")).each do |choice|
      open FOUND
      assert_step(to: choice.number) { choose(choice) }
      assert_selector ".trail .chip", count: 2
      assert_selector ".column button[data-filter=#{choice.filter.to_json}][aria-pressed=true]"
    end
  end

  in_each_theme "years narrow, and a chip takes away what it says" do
    open FOUND
    all = total
    unfold
    assert_step { fill_in("From", with: 2010) && fill_in("To", with: 2020) && click_button("Set") }
    assert_operator total, :<, all
    assert_step(to: all) { find(".chip", text: "2010 to 2020").click_button }
  end

  # Where the button and the list below it stand, with the number there and as if it had not come yet
  PLACES = <<~'JS'.freeze
    [true, false].map(known => {
      document.querySelector('.close .says').toggleAttribute('data-known', known);
      return ['.close button', '.close .hits'].map(it => { const { x, y } = document.querySelector(it).getBoundingClientRect(); return [x, y]; }).join();
    })
  JS

  in_each_theme "beside what is close in meaning stands how many taking it in finds, and nothing moves when that comes" do
    [ NARROW, WIDE ].each do |size|
      resize size
      open "/search/results?q=sleep+apnea"
      assert_selector ".close .says[data-known]", text: /gives [\d,]+ results?\./, wait: SLOW
      assert_no_text "Taking them in can bring more"
      assert_equal 1, page.evaluate_script(PLACES).uniq.size
    end
    page.execute_script("document.querySelector('.close .says').setAttribute('data-known', '')")
    number = find(".close .says").text[/gives ([\d,]+)/, 1].delete(",").to_i
    assert_step(to: number) { click_button "Take them in" }
  end

  in_each_theme "a tag of a document that is open narrows" do
    open FOUND
    assert_step { first(".hit h3 a").click }
    assert_selector "#drawer .drawer-body .document-text"
    first("#drawer .part .tag-row button.thing").click
    narrow = find("#drawer .actions a", text: "Narrow to it")
    assert_step { narrow.click }
    assert_selector ".trail .chip", count: 2
  end

  def focused = page.evaluate_script("document.activeElement.dataset.filter ?? document.activeElement.tagName")

  test "the keyboard stays at the value that it narrowed by" do
    open FOUND
    unfold
    value = first(".column button[data-filter]")
    filter = value["data-filter"]
    assert_step { value.send_keys(:enter) }
    assert_equal filter, focused
    assert_step { find(".trail .chip", match: :first).find("button").send_keys(:enter) }
    assert_not_equal "BODY", focused
  end

  test "the address names a document only while the drawer shows it" do
    open FOUND
    first(".hit h3 a").click
    assert_selector "#drawer .drawer-body .document-text"
    assert_match(/[?&]d=\d+/, address)
    first("#drawer .part .tag-row button.thing").click
    assert_selector "#drawer .kind-name", text: /tag/i
    assert_no_match(/[?&]d=/, address)
    assert_selector "#drawer .drawer-body h2"
    go_back
    assert_selector "#drawer .drawer-body .document-text"
  end

  test "the graph of a statement has its document in the drawer, also when that was open before" do
    open FOUND
    first(".hit h3 a").click
    title = find("#drawer .drawer-body h2").text
    first("#drawer .sentence").click
    assert_selector "#drawer .kind-name", text: /proposition/i
    find("#drawer .actions a", text: "Show in graph").click
    assert_selector "#drawer .drawer-body h2", text: title
    assert_selector "#drawer .kind-name", text: /article/i
  end

  def wider(box) = page.evaluate_script("(box => box.scrollWidth - box.clientWidth)(document.querySelector(#{box.to_json}))")

  test "on a phone no table and no list of the caretakers is wider than its frame" do
    user = User.create(email_address: "phone@example.org", password: "long enough to do", admin: true)
    make_source("ashelfwithanamethatisquitealotlongerthanascreenis", collection: place)
    resize NARROW
    visit "/session/new"
    fill_in("Email address", with: user.email_address) && fill_in("Password", with: "long enough to do")
    find("form [type=submit]").click
    assert_no_selector "input[type=password]"
    visit "/collections"
    assert_equal 0, wider(".panel.scroll"), "collections"
    visit collection_sources_path(place)
    assert_selector ".stacks tbody tr"
    assert_equal 0, wider(".panel.scroll"), "sources"
    open "/memory"
    assert_selector ".team"
    assert_equal 0, wider(".teams"), "caretakers"
  end

  in_each_theme "a copied link opens the same search for somebody else" do
    open FOUND
    choose(choices(".column").first)
    settled
    copied, found, titles = page.current_url, total, all(".results > .hits h3").map(&:text)
    using_session("somebody else") do
      ready(WIDE)
      visit copied
      settled
      assert_equal [ found, titles ], [ total, all(".results > .hits h3").map(&:text) ]
      assert_selector ".trail .chip", count: 2
    end
  end

  in_each_theme "a search of nothing but filters works in every tab" do
    open "/search/results"
    choice = choices(".column").find { it.number > 1 }
    query  = "f=#{ERB::Util.url_encode(choice.filter)}"
    TABS.each do |tab|
      open "/search/#{tab}?#{query}"
      assert_equal choice.number, total, tab
      assert_no_selector ".tab [role=alert] p", visible: true
    end
  end

  in_each_theme "the marks of the distributions narrow" do
    open "/search/charts?q=#{WORDS}"
    figures = all(".charts .panels > .figure", minimum: 1).size
    assert_operator figures, :>, 1
    first(".charts button", text: "Table").click
    row = first(".charts table button")
    assert_step { row.click }
    assert_selector ".trail .chip", count: 2
  end

  in_each_theme "what the documents share is drawn, and narrows" do
    open "/search/graph?q=#{WORDS}"
    assert_selector ".graph canvas"
    numbers = all(".graph .shared button.sug .num").map { it.text.to_i }
    tried(numbers.each_with_index.to_a).each do |number, at|
      open "/search/graph?q=#{WORDS}"
      assert_step(to: number) { all(".graph .shared button.sug")[at].click }
    end
  end

  in_each_theme "a link from one document to another is drawn, and said in words with its kind" do
    from = Document.where(collection_id: place.id).live.stored.order(:id).first
    to   = Document.where(collection_id: place.id, kind: from.kind, scope_source_id: from.scope_source_id).live.stored.exclude(id: from.id).order(:id).first
    Link.dataset.insert(document_id: from.id, to_key: to.key, kind: "<b>embed</b>")
    open "/search/graph?f=only..#{from.id}-#{to.id}"
    drawn
    assert_equal 1, made[:heads], "the head of its arrow"
    assert_selector ".graph .legend", text: "Leads to"
    row = find(".graph details.linked li")
    assert_equal [ from.title, to.title ], row.all("button").map(&:text)
    assert_match(/→.*<b>embed<\/b>\z/m, row.text, "the kind is what the source wrote, as letters")
    assert_no_selector ".graph .linked b"
    row.all("button").last.click
    assert_selector "#drawer .part h3", text: "Linked from"
    assert_selector "#drawer .part .things button.thing", text: from.title
  ensure
    Link.where(document_id: from.id).delete if from
  end

  in_each_theme "a document of the graph opens beside it, and Back closes it" do
    open "/search/graph?q=#{WORDS}"
    find(".graph details.drawn summary").click
    first(".graph details.drawn li button").click
    assert_selector "#drawer .drawer-body h2"
    go_back
    assert_no_selector "#drawer .drawer-body"
    assert_equal "/search/graph?q=#{WORDS}", address
  end

  in_each_theme "a question is asked of what was found, and what it cites is a step of the search" do
    Htmseek::Crew.model = ScriptedCrew.model(plan: { question: QUESTION, searches: [ WORDS ] })
    open "/search/ask?q=#{WORDS}"
    found = total
    assert_text "reads only the #{found} "
    fill_in "Your question", with: QUESTION
    click_button "Ask the crew"
    assert_selector "article.findings[data-state=answered]", wait: SLOW
    assert_selector ".asked-of", text: /the #{found} .* that match “#{WORDS}”/
    assert_match(/r=\d{8}-\d{6}-\h{6}/, address)
    keep = find(".actions a", text: /Keep only the/)
    cited = keep.text[/\d+/] || 1
    assert_step(to: cited.to_i) { keep.click }
    go_back
    assert_selector "article.findings[data-state=answered] h1", text: QUESTION
  end

  # Asks it in the form that is open, and waits for the answer
  def ask(question = QUESTION)
    fill_in "Your question", with: question
    click_button "Ask the crew"
    assert_answer question
  end

  def assert_answer(question = QUESTION) = assert_selector("article.findings[data-state=answered] h1", text: question, wait: SLOW)
  def assert_form(question = QUESTION)   = assert_field("Your question", with: question, wait: SLOW)
  def script(**)   = Htmseek::Crew.model = ScriptedCrew.model(plan: { question: QUESTION, searches: [ WORDS ] }, **)
  def written      = Htmseek::Crew.for(place).pages.list.size

  test "Back from an answer is the form with its question, and Forward the answer, without asking again" do
    script
    open FOUND
    find(".tabs a", text: "Ask").click
    settled
    form = address
    ask
    answer = address

    page.driver.browser.navigate.refresh
    assert_answer
    go_back
    assert_form
    assert_equal form, address
    go_forward
    assert_answer
    assert_equal answer, address
    assert_equal 1, written, "the crew was asked once"

    go_back
    assert_form
    go_back
    assert_selector ".results .hit", minimum: 1, wait: SLOW
    assert_equal FOUND, address
  end

  test "Back goes from a second question to the first answer, and then to the form" do
    script
    open "/search/ask?q=#{WORDS}"
    form = address
    ask
    first = address
    fill_in "Follow-up question", with: "And in children?"
    find("form.follow-up button").click
    assert_answer "And in children?"
    go_back
    assert_answer
    assert_equal first, address
    go_back
    assert_form
    assert_equal form, address

    go_forward
    assert_answer
    click_button "New question"
    assert_form ""
    go_back
    assert_answer
    assert_equal 2, written
  end

  # How a real server sends events: as they come. action_controller/test_case, which any test of a helper
  # loads, lets every controller answer only when it is done, so nothing would be seen of a crew at work
  def streaming(controller = Api::QuestionsController)
    live = { new_controller_thread: :original_new_controller_thread, clean_up_thread_locals: :original_clean_up_thread_locals }
    live.each { |name, original| controller.define_method(name) { |*given, &work| send(original, *given, &work) } }
    yield
  ensure
    live.each_key { controller.remove_method(it) }
  end

  test "Back from an answer that is being written leaves the crew at work, and Forward watches it" do
    gate = Concurrent::Event.new
    script(skeptic: ->(message) { gate.wait(3 * SLOW) && ScriptedCrew::APPROVES.(message) })
    streaming do
      open "/search/ask?q=#{WORDS}"
      fill_in "Your question", with: QUESTION
      click_button "Ask the crew"
      assert_selector "article.findings[aria-busy] h1", text: QUESTION, wait: SLOW
      go_back
      assert_form
      assert_selector ".message.busy", text: QUESTION, wait: SLOW
      go_forward
      assert_selector "article.findings[aria-busy] h1", text: QUESTION, wait: SLOW
      gate.set
      assert_answer
      assert_equal 1, written
    end
  ensure
    gate&.set
  end

  test "Back from the copied link of an answer is the page before it, as no form was there" do
    script
    open "/search/ask?q=#{WORDS}"
    ask
    open address
    assert_answer
    go_back
    until_true { page.current_url == "about:blank" }
  end

  test "an old address that asks at once does not ask again after Back" do
    script
    open FOUND
    # A link, as a page that is still loading takes an address set by a script for no step
    page.execute_script("document.body.prepend(Object.assign(document.createElement('a'), { id: 'old', textContent: 'Ask about it', href: #{"#/ask?#{{ q: QUESTION }.to_query}".to_json} }))")
    find("#old").click
    assert_answer
    go_back
    assert_form
    assert_equal "/search/ask", address
    go_back
    assert_selector ".results .hit", minimum: 1, wait: SLOW
    assert_equal 1, written
  end

  test "an answer that is removed gives way to the form before it, which is there once" do
    user = User.create(email_address: "remover@example.org", password: "long enough to do", admin: true)
    visit "/session/new"
    fill_in("Email address", with: user.email_address) && fill_in("Password", with: "long enough to do")
    find("form [type=submit]").click
    assert_no_selector "input[type=password]"
    script
    open FOUND
    find(".tabs a", text: "Ask").click
    settled
    ask
    find("nav.earlier summary").click # folded above the page
    find("nav.earlier li", text: QUESTION).hover # which shows the button
    remove = find("nav.earlier li button")
    2.times { remove.click }
    assert_form
    assert_equal "/search/ask?q=#{WORDS}", address
    assert_empty complaints

    go_forward # to the answer that is not there
    assert_selector ".findings.new .message", text: "not there any more", wait: SLOW
    assert_form
    assert complaints.all? { it.include?("404") }
    go_back
    assert_selector ".results .hit", minimum: 1, wait: SLOW
    assert_equal FOUND, address
  ensure
    user&.destroy
  end

  in_each_theme "nothing is wider than a phone" do
    resize NARROW
    open
    assert_equal 0, overhang, "the start page"
    TABS.each do |tab|
      open "/search/#{tab}?q=#{WORDS}"
      assert_equal 0, overhang, tab
    end
  end

  test "Ask of the rail asks of the search that is open" do
    open "/search/graph?q=#{WORDS}&d=#{Document.where(collection_id: place.id).min(:id)}"
    found = total
    assert_step(to: found) { find("#rail-ask").click }
    assert_equal "/search/ask?q=#{WORDS}", address
    assert_text "reads only the #{found} "
    open
    find("#rail-ask").click
    until_true { address == "/search/ask" }
  end

  test "the rail marks the page that is open, and the tab Ask is its Ask" do
    open FOUND
    assert_marked "search"
    find(".tabs a", text: "Ask").click
    assert_marked "ask"
    assert_equal "/search/ask?q=#{WORDS}", address
    go_back
    assert_marked "search"
    assert_equal FOUND, address
    open
    assert_marked "start"
  end

  in_each_theme "on a phone a visitor has the whole rail before him" do
    resize NARROW
    open FOUND
    edges = page.evaluate_script("[...document.querySelectorAll('#rail > a.view, #rail > .theme-switch')].map(it => { const box = it.getBoundingClientRect(); return [it.id || 'theme', Math.round(box.left), Math.round(box.right)]; })")
    assert_equal "rail-session", edges.last.first
    assert_empty edges.reject { |_, left, right| left >= 0 && right <= NARROW.first }, "these are cut off"
    assert_empty edges.each_cons(2).select { |before, after| after[1] < before[2] }, "these overlap"
  end

  test "the addresses from before lead to what took their place" do
    one = Document.where(collection_id: place.id).min(:id)
    { "/ask" => "/search/ask", "/graph" => "/search/graph", "/graph?article=#{one}" => "/search/graph?f=only..#{one}&d=#{one}", "/observatory" => "/search/charts", "/knowledge?entity=3" => "/search/graph",
      "/compare?q=ferns" => "/search/results?q=ferns", "/search?in=authors.people&q=lee" => "/search/results?q=lee" }.each do |old, now|
      visit "about:blank"
      visit collection_path(place, anchor: old)
      until_true { address == now }
    end
  end
end
