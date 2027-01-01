require "selenium-webdriver"
require "tmpdir"

# Whether the browser of the browser tests is there. When it is not, the first test fails with a sentence
# of the project's own and the others are skipped with a word of why, so a gate is red once and not for
# every test. Who has no Chrome can leave them out; they are counted as skipped then, never as passed.
#
# Each worker of a parallel run starts a browser of its own, and all of them would miss it: the one
# that comes first makes a file that the others find, so it is still said once in a run.
class Chrome
  LEAVE_OUT = "HTMSEEK_BROWSER_TESTS".freeze
  LEFT_OUT  = "The browser tests are left out (#{LEAVE_OUT}=no), so the search page was not tested.".freeze
  SAID      = "Chrome did not start: the first browser test that failed says more.".freeze

  # @param env [Hash{String => String}]
  # @param once [String, nil] a file that is not there yet, the same for all processes of the run
  def initialize(env = ENV, once: nil)
    @env  = env
    @once = once
  end

  def left_out? = @env[LEAVE_OUT] == "no"

  # Looks for the browser by the block, before any test runs. One that is not found does not end the
  # run there: the first test says so.
  #
  # @return [Boolean] whether it was looked for and found
  def find
    return false if left_out?

    yield
    true
  rescue Selenium::WebDriver::Error::WebDriverError => error
    @missing = error
    false
  end

  # Starts the browser by the block, which gives the one that is there when it has started before. It is called
  # for every test: each class of tests has a browser of its own, and any of them may not start.
  #
  # @raise [Minitest::Assertion] when it does not start, the first time
  # @raise [Minitest::Skip] every time after, and when the tests are left out
  def start
    raise Minitest::Skip, LEFT_OUT if left_out?
    raise Minitest::Skip, SAID if @said
    raise @missing if @missing

    yield
  rescue Selenium::WebDriver::Error::WebDriverError => error
    @said = true
    raise first? ? Minitest::Assertion.new(needed(error)) : Minitest::Skip.new(SAID)
  end

  # @return [Boolean] whether no other process of the run has said it; who asks has said it
  def first?
    @once.nil? || File.open(@once, "wx").close.nil? # x: only when it is not there
  rescue Errno::EEXIST
    false
  end

  # @return [String] what to do about it
  def needed(error)
    "The browser tests need Chrome, and it did not start (#{error.class.name.demodulize}: #{error.message.lines.first.to_s.strip}). " \
      "Install Google Chrome, or leave these tests out with #{LEAVE_OUT}=no: they are then counted as skipped, and the search page is not tested."
  end
end
