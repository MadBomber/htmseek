require_relative "browser_test"

# What a browser test leaves behind when it fails at its end: nothing, as when it passes
class BrowserTeardownTest < ActiveSupport::TestCase
  self.takes_back = false # the browser test inside has a server, which waits for what this one holds

  # Runs one browser test that is not of the suite. Without a browser there is nothing to say of it
  #
  # @return [Minitest::Result]
  def run_one(&body)
    one = Class.new(BrowserTest) do
      define_method(:test_one, &body)
      define_method(:take_failed_screenshot) { nil }
    end
    Minitest::Runnable.runnables.delete(one)
    one.new(:test_one).run.tap { skip it.failure.message if it.skipped? }
  end

  test "a complaint in the console fails the test, and the next one still finds nothing of it" do
    folder = scripted = office = nil
    result = run_one do
      folder, office = @folder, Htmseek::Crew.offices[place]
      Htmseek::Crew.model = scripted = Object.new
      open "/search/results"
      page.execute_script("console.error('said by the test')")
    end

    assert_match(/the browser's console.*said by the test/m, result.failures.sole.message)
    refute_same scripted, Htmseek::Crew.model, "the model of the test is still the crew's"
    refute_same office, Htmseek::Crew.offices[fixture_collection], "the office of the test is still the collection's"
    refute Dir.exist?(folder), "the folder of the answers is still there"
    assert_raises(WebMock::NetConnectNotAllowedError) { Net::HTTP.get(URI("http://127.0.0.1:9/__identify__")) }
  end

  # The page that says the server is up has no icon of its own, so the browser asks for /favicon.ico,
  # which is not there. It asks when it has the time: mostly after the test had gone on to the next
  # page, and now and then, on a busy machine, before the test looked at the console.
  test "a page without an icon makes the browser complain, sooner or later" do
    heard = nil
    result = run_one do
      visit rails_health_check_path
      until_true { (heard = complaints.grep(/favicon\.ico.*404/)).any? }
    end

    assert_predicate result, :passed?, result.failures.map(&:message).join
    assert_equal 1, heard.size
  end

  test "a theme is chosen without opening such a page, and the page that is opened has it" do
    before = theme = nil
    result = run_one do
      with_theme(Htmseek.registry.themes.last.name) do
        before = page.current_url
        open "/search/results"
        theme = page.evaluate_script("document.documentElement.dataset.theme")
      end
    end

    assert_predicate result, :passed?, result.failures.map(&:message).join
    assert_no_match(/\Ahttp/, before)
    assert_equal Htmseek.registry.themes.last.name, theme
  end

  # Of a browser that is not there nobody asks a picture either: Selenium would try once more, and say so in its own words
  test "a browser that does not start is said in the project's sentence and in no other" do
    one = Class.new(BrowserTest) do
      define_method(:test_one) { flunk "it ran" }
      define_method(:page) { raise Selenium::WebDriver::Error::SessionNotCreatedError, "session not created" }
    end
    Minitest::Runnable.runnables.delete(one)
    first, second = stub_const(BrowserTest, :CHROME, Chrome.new({})) do
      Capybara::Session.stub(:instance_created?, true) { Array.new(2) { one.new(:test_one).run } } # that of a class before it
    end

    assert_match(/\AThe browser tests need Chrome, and it did not start/, first.failures.sole.message)
    assert_equal Chrome::SAID, second.failures.sole.message
  end

  test "one that passes is not failed by the test before it" do
    assert_predicate run_one { open "/search/results" }, :passed?
  end
end
