require "test_helper"
require_relative "chrome"

# A missing browser is said once, in words that say what to do
class ChromeTest < ActiveSupport::TestCase
  def refusing = ->(*) { raise Selenium::WebDriver::Error::SessionNotCreatedError, "session not created: no chrome binary at /nowhere\nat line 1\nat line 2" }

  def raised(chrome, by) = assert_raises(Minitest::Assertion, Minitest::Skip) { chrome.start(&by) }

  test "the first test fails and says what is needed and how to leave them out, the others are skipped" do
    chrome = Chrome.new({})
    first, second, third = Array.new(3) { raised(chrome, refusing) }

    assert_instance_of Minitest::Assertion, first
    assert_match(/\AThe browser tests need Chrome, and it did not start \(SessionNotCreatedError: session not created: no chrome binary at \/nowhere\)\. Install Google Chrome, or leave these tests out with HTMSEEK_BROWSER_TESTS=no/, first.message)
    assert_no_match(/at line/, first.message)
    assert_equal [ Minitest::Skip, Minitest::Skip, Chrome::SAID ], [ second.class, third.class, third.message ]
  end

  test "of the workers of a run, the one that misses it first says so, and the tests of all others are skipped" do
    Dir.mktmpdir do |folder|
      first, second, third = Array.new(3) { Chrome.new({}, once: File.join(folder, "said")) }
      raised = [ first, second, first, third ].map { raised(it, refusing) }

      assert_equal [ Minitest::Assertion, Minitest::Skip, Minitest::Skip, Minitest::Skip ], raised.map(&:class)
      assert_match(/\AThe browser tests need Chrome/, raised.first.message)
      assert_equal [ Chrome::SAID ] * 3, raised.drop(1).map(&:message)
    end
  end

  test "one that does not start after another did, as that of a later class, is said in the same words" do
    chrome, times = Chrome.new({}), 0
    2.times { chrome.start { times += 1 } }
    first, second = Array.new(2) { raised(chrome, refusing) }

    assert_equal 2, times
    assert_match(/\AThe browser tests need Chrome, and it did not start \(SessionNotCreatedError/, first.message)
    assert_equal [ Minitest::Assertion, Minitest::Skip ], [ first.class, second.class ]
  end

  test "what the workers of a run share for it is in the checkout's tmp, as all that a run writes" do
    require_relative "browser_test"
    assert_equal Rails.root.join("tmp").to_s, File.dirname(BrowserTest::SAID_ONCE)
  end

  test "a browser that is not found before the tests does not end the run: the first test says so, once" do
    chrome = Chrome.new({})
    assert_nothing_raised { chrome.find(&refusing) }
    first, second = Array.new(2) { raised(chrome, -> { flunk "started" }) }

    assert_match(/\AThe browser tests need Chrome, and it did not start \(SessionNotCreatedError: session not created/, first.message)
    assert_equal [ Minitest::Assertion, Minitest::Skip ], [ first.class, second.class ]
    assert_equal false, Chrome.new({}).find(&refusing)
  end

  test "left out, it is not looked for either" do
    assert_nothing_raised { Chrome.new({ "HTMSEEK_BROWSER_TESTS" => "no" }).find { flunk "looked for" } }
    assert_equal [ false, true ], [ Chrome.new({ "HTMSEEK_BROWSER_TESTS" => "no" }).find { :found }, Chrome.new({}).find { :found } ]
  end

  test "left out, every test is skipped and says that the page was not tested; nothing is started" do
    chrome = Chrome.new({ "HTMSEEK_BROWSER_TESTS" => "no" })

    assert_predicate chrome, :left_out?
    assert_equal [ Minitest::Skip, Chrome::LEFT_OUT ], raised(chrome, -> { flunk "started" }).then { [ it.class, it.message ] }
    assert_match(/was not tested/, Chrome::LEFT_OUT)
  end

  test "any other word in its place leaves nothing out" do
    refute %w[yes 0 false NO].push(nil).any? { Chrome.new({ "HTMSEEK_BROWSER_TESTS" => it }).left_out? }
  end

  test "another error than the browser's is not taken for a missing browser" do
    assert_raises(ArgumentError) { Chrome.new({}).start { raise ArgumentError, "mine" } }
  end
end
