require "test_helper"
require "capybara/rails"
require "selenium-webdriver"
require_relative "fake_models"
require_relative "chrome"
require_relative "replaced_node"

# The search page as a reader has it: a real browser (Chrome without a window), the real server and the
# memory of the fixture. No model is asked: what is close in meaning comes from FakeModels, and the crew
# follows a script.
#
# The same tests run with the plugins as shipped (asgard test_check) and with those of the tests only
# (asgard core_alone_check), so they name no value that only one of them has: they take what is offered.
class BrowserTest < ActionDispatch::SystemTestCase
  self.takes_back = false # the server has connections of its own, which must see what is written

  WIDE   = [ 1440, 1000 ].freeze
  NARROW = [ 390, 844 ].freeze
  SLOW   = 20 # seconds that anything may take before the test gives up; none of them is waited for when it is there sooner

  # The browser, and the question whether the server is up. Nothing else, so also no model
  REACHED = [ :selenium, ->(uri) { uri.path == "/__identify__" } ].freeze

  # One for the whole run: a browser that does not start is said once, by whichever worker meets it first
  SAID_ONCE = Rails.root.join("tmp", "htmseek-no-chrome-#{Process.pid}-#{SecureRandom.hex(4)}").to_s.freeze
  CHROME    = Chrome.new(once: SAID_ONCE)
  at_exit { FileUtils.rm_f(SAID_ONCE) if SAID_ONCE.include?("-#{Process.pid}-") } # the process that began the run

  # What the page says of itself while an answer is on its way
  BUSY = "[aria-busy=true], .loading"

  # Whether the tab that is marked leads to the search of the address. The document that is open and the
  # answer that is read are no search: the tabs are not written anew for them.
  HEARD = <<~'JS'.freeze
    (() => {
      const search = hash => {
        const [path, query = ''] = hash.split(/\?(.*)/s), params = new URLSearchParams(query);
        for (const name of ['d', 'r']) params.delete(name);
        return JSON.stringify([path, [...params].sort()]);
      };
      const marked = document.querySelector(".tabs a[aria-current='page']");
      return Boolean(marked) && search(marked.getAttribute('href')) === search(location.hash);
    })()
  JS

  # A number, and the filter that shall find as many
  Choice = Data.define(:filter, :number)

  # Capybara asks Chrome to forget what it stored for the origin "*", and newer ones refuse that as no
  # address. This application stores nothing but cookies.
  module CleanStart
    def reset!
      return unless @browser

      window_handles.drop(1).each { close_window(it) }
      switch_to_window(window_handles.first)
      @browser.navigate.to("about:blank")
      @browser.execute_cdp("Network.clearBrowserCookies")
    end
  end

  # Selenium logs why it has no driver with a backtrace, before Chrome says it in a sentence. Its line
  # that names what is missing (selenium_manager) stays
  Selenium::WebDriver.logger.ignore(:driver_finder)

  found = CHROME.find do
    driven_by :selenium, using: :headless_chrome, screen_size: WIDE do |options|
      options.logging_prefs = { browser: "ALL" }
      options.add_argument("--hide-scrollbars")
      # Chrome gives no WebGL where there is no graphics card, as on a runner of GitHub, unless it may draw with its
      # own software. Where there is a card it uses that all the same. "Unsafe" is for pages of others; these are ours
      options.add_argument("--enable-unsafe-swiftshader")
    end
  end
  driven_by :rack_test unless found # Rails looks for Chrome again otherwise, and nothing is there to say it in our words

  # The browsers that this process started
  STARTED = []

  class << self
    # Closes the browsers of this process, for one that ends without the usual end. None is waited for long
    #
    # @return [nil]
    def quit
      WebMock.disable_net_connect!(allow: REACHED)
      STARTED.each { |browser| Timeout.timeout(5) { browser.quit } }
      nil
    rescue StandardError
      nil
    end

    # One test for each theme that is there
    #
    # @param name [String]
    def in_each_theme(name, &block)
      Htmseek.registry.themes.each do |theme|
        test("#{name}, in the theme #{theme.name}") { with_theme(theme.name) { instance_exec(&block) } }
      end
    end
  end

  # The embedding of a question and its tags are made up, for the server's threads too
  def run = FakeModels.new(MemoryFixture.new).during { super }

  setup do
    WebMock.disable_net_connect!(allow: REACHED)
    ready(WIDE)
    MemoryFixture.new.load!
    forget_answers
    Htmseek::Crew.offices[place] = Htmseek::Crew::Office.new(place.slug, place.answers_namespace, pages: Htmseek::Crew::Pages.new(@folder = Dir.mktmpdir))
    Capybara.enable_aria_label = true
  end

  # Whatever the console said and whether the browser started: the next test finds nothing of this one
  teardown do
    assert_empty complaints, "the browser's console" if @ready
  ensure
    Htmseek::Crew.model = nil
    forget_answers
    FileUtils.remove_entry(@folder) if @folder
    WebMock.disable_net_connect!
  end

  # A browser that did not start is not asked for a picture: it would be tried once more, and fail in Selenium's own words
  def take_failed_screenshot = (super if @ready)

  private
    def place = fixture_collection

    # What is kept of a memory is not of the next, at the same revision
    def forget_answers
      Htmseek::Caretakers.offices.values.each { it.queue.finish }
      [ Htmseek::Dataset.shelves, Htmseek::Dataset.parts, Htmseek::Crew.offices, Htmseek::Caretakers.offices ].each(&:clear)
      Htmseek::Memory.reset!
      Htmseek::Health.reset!
      Htmseek::ResultSet::Asking.reset!
    end

    # @return [Array<String>] errors in the console since the last look
    def complaints = page.driver.browser.logs.get(:browser).select { it.level == "SEVERE" }.map(&:message)

    # The browser of the present session, which somebody else has another of
    def ready(size)
      CHROME.start { page.driver.browser }
      unless page.driver.is_a?(CleanStart) # each class of tests has a driver of its own
        STARTED << page.driver.extend(CleanStart).browser
        at_exit { WebMock.disable_net_connect!(allow: REACHED) } # runs before that of the browser, which tells it to end
      end
      resize(size)
      @ready = true
    end

    # Without the window's own frame, so that 390 is what the page has
    def resize((width, height))
      page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride", width:, height:, deviceScaleFactor: 1, mobile: false)
    end

    # The cookie is given to the browser for the server's address, without a page of it: the only one
    # that needs nothing is the one that says the server is up, and the browser asks for an icon of it
    # that is not there, see BrowserTeardownTest
    def with_theme(name)
      page.driver.browser.execute_cdp("Network.setCookie", name: "theme", value: name, url: page.server.base_url)
      @theme = name
      yield
      assert_equal name, page.evaluate_script("document.documentElement.dataset.theme")
    end

    # Opens the page anew, as from a link
    #
    # @param address [String] what stands behind the #, such as "/search/graph?q=leukemia"
    # @param folded [Boolean] true: the sections of the column stay closed, as a reader has them at first
    def open(address = "", folded: false)
      visit "about:blank"
      visit collection_path(place, anchor: address.presence)
      settled
      return if folded

      unfold
      settled # a panel that was closed is not in sight, and may still wait for its answer
    end

    # @return [String] what stands behind the #
    def address = page.evaluate_script("location.hash").delete_prefix("#")

    # Waits until every part of the page has its answer. The open tab is there a moment after the page
    # The page has heard of its address and has nothing on its way. A link, and a step back or forward,
    # change the address at once and the page hears of it a moment later (hashchange), so what was drawn
    # before is no sign of that. The tabs are: the page writes them anew in the turn in which it hears,
    # each with the search of the address, and is busy from then. On a phone the column can be in the
    # place of the tab.
    def settled
      until_true { page.evaluate_script(HEARD) } if address.start_with?("/search")
      assert_selector(".tab > *, .narrowing .side", wait: SLOW) if address.start_with?("/search")
      assert_no_selector(BUSY, wait: SLOW)
    end

    # The one entry of the rail that is marked as the page that is open. It waits for the mark, as the
    # page sets it when it hears of the address, which is after the address has changed.
    #
    # @param name [String] such as "ask"
    def assert_marked(name)
      assert_selector("#rail #rail-#{name}[aria-current='page']", wait: SLOW)
      assert_equal [ "rail-#{name}" ], all("#rail a.view[aria-current]").map { it[:id] }, "more than one entry is marked"
    end

    # @return [Integer] how many documents the page says there are
    def total = find(".total .num").text.delete(",").to_i

    # One step, whatever it is, and the way back from it: the address and the number are what they were
    #
    # @param to [Integer] how many documents there have to be after it
    def assert_step(to: nil)
      before = [ address, total ]
      yield
      settled
      assert_not_equal before.first, address, "that was no step"
      assert_equal to, total, "the number that was shown is not what #{address} finds" if to
      reached = address
      go_back
      until_true { address == before.first }
      settled
      assert_equal before, [ address, total ]
      go_forward
      until_true { address == reached }
      settled
    end

    # Tries again until the block is true, as Capybara does for what is on the page
    def until_true(&)
      page.document.synchronize(SLOW, errors: [ Capybara::ExpectationNotMet ]) { yield || raise(Capybara::ExpectationNotMet, "It did not come to that: #{address}") }
    end

    # @param within [String] a selector
    # @return [Array<Choice>] the values there that would narrow the search, the most frequent first
    def choices(within)
      unfold
      now = total
      all("#{within} button[data-filter][aria-pressed=false]", minimum: 1)
        .map { Choice.new(it["data-filter"], it.find(".num").text.delete(",").to_i) }
        .select { it.number.between?(1, now - 1) }.sort_by { -it.number }
    end

    # @param choice [Choice]
    def choose(choice, within: ".view-search")
      unfold
      find("#{within} button[data-filter=#{choice.filter.to_json}]", match: :first).click
    end

    # Opens every section of the column, also of one that is not in sight. They are closed in a page that is opened
    # anew. No click: the page may still move under it. That a click opens them is for FoldsTest
    def unfold
      page.execute_script("document.querySelectorAll(arguments[0]).forEach(it => { it.open = true; })", ".side .fold")
    end

    # @return [Integer] pixels that the page is wider than the window
    def overhang = page.evaluate_script("Math.max(...[document.documentElement, document.getElementById('stage')].map(it => it.scrollWidth - it.clientWidth))")
end
