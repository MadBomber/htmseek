require "test_helper"
require "tmpdir"

class FailureLogTest < ActiveSupport::TestCase
  # Tests that are not of the run
  class Plain < Minitest::Test
    def self.runnable_methods = []
    def test_one = nil
  end

  # One with a method of the name that Minitest has for what a result says besides, as HtmseekMatchingTest has
  class Odd < Plain
    def metadata(of) = of
  end

  setup    { @root = Dir.mktmpdir }
  teardown { FileUtils.remove_entry(@root) }

  # As Minitest makes them
  def result(name, *failures, worker: nil) = Minitest::Result.new(name).tap { it.klass, it.failures = "SomeTest", failures }.tap { it.metadata[:worker] = worker if worker }
  def failure(words)          = Minitest::Assertion.new(words).tap { it.set_backtrace([ "some_test.rb:3:in 'test_a'" ]) }

  # @return [String, nil] what is in the file after a run with these results
  def log_of(*results, seed: 7)
    log = FailureLog.new(root: @root, seed:).tap(&:start)
    yield if block_given?
    results.each { log.record(it) }
    log.report
    file = File.join(@root, FailureLog::FILE)
    File.read(file) if File.exist?(file)
  end

  test "it says which tests failed, with what, and in which run" do
    text = log_of(result("test_a"), result("test_b", failure("Expected 1, not 2.")))
    [ "1 of 2 failed", "seed 7", "SomeTest#test_b", "Expected 1, not 2.", "database #{HTM.config.actual_database_name}" ].each { assert_includes text, it }
    assert_not_includes text, "test_a"
  end

  test "a later run adds to it, and one that passes leaves it as it is" do
    first = log_of(result("test_a", failure("one")))
    assert_equal first, log_of(result("test_a"))
    both = log_of(result("test_c", failure("two")), seed: 8)
    assert both.start_with?(first)
    assert_includes both, "seed 8"
  end

  test "a run of one process says so, and needs no more than the seed" do
    text = log_of(result("test_a", failure("x")))
    assert_includes text, "seed 7, workers 1, head"
    assert_no_match(/worker \d|#{Replay::SETTING}/, text)
    assert_not File.exist?(File.join(@root, FailureLog::ORDERS))
  end

  test "a parallel run has one entry, with the number of workers and the worker of each failure" do
    text = log_of(result("test_a", worker: 0), result("test_b", failure("one"), worker: 2), result("test_c", worker: 1), result("test_d", failure("two"), worker: 0))

    assert_equal 1, text.scan(/^={20} /).size
    assert_includes text, "2 of 4 failed\nseed 7, workers 3, head"
    assert_includes text, "SomeTest#test_b (worker 2)\nFailure: one"
    assert_includes text, "SomeTest#test_d (worker 0)\nFailure: two"
  end

  test "what a worker ran before its last failure is written down in its order, for Replay, and the entry names the file" do
    results = [ result("test_a", worker: 1), result("test_x", worker: 0), result("test_b", failure("one"), worker: 1), result("test_c", worker: 1),
                result("test_d", failure("two"), worker: 1), result("test_e", worker: 1), result("test_y", worker: 0) ]
    text  = log_of(*results, seed: 31)
    files = Dir.children(File.join(@root, FailureLog::ORDERS))

    assert_match(/\A\d{8}-\d{6}-seed-31-worker-1\.txt\z/, files.sole)
    assert_equal %w[SomeTest#test_a SomeTest#test_b SomeTest#test_c SomeTest#test_d], File.readlines(File.join(@root, FailureLog::ORDERS, files.sole), chomp: true)
    assert_includes text, "worker 1 ran 4 tests up to its last failure. The same tests in the same order, in one process: " \
                          "HTMSEEK_TEST_REPLAY=tmp/test_orders/#{files.sole} SEED=31, with the plugins named above and the command of this run"
  end

  test "every test says which worker ran it, and none does in a run of one process" do
    assert_equal [ parallel_worker_id ] * 2, [ Plain, Odd ].map { FailureLog.worker(it.new("test_one").run) }
    assert_nil FailureLog.worker(result("test_a"))
  end

  test "nothing is written when nothing failed, or was only left out" do
    assert_nil log_of(result("test_a"), result("test_b", Minitest::Skip.new("no node")))
  end

  test "an error is told with its class" do
    assert_match(/Error: .*KeyError: no such key/m, log_of(result("test_a", Minitest::UnexpectedError.new(KeyError.new("no such key").tap { it.set_backtrace([ "a.rb:1" ]) }))))
  end

  test "files that were written during the run are named" do
    text = log_of(result("test_a", failure("x"))) do
      FileUtils.mkdir_p("#{@root}/lib")
      File.write("#{@root}/lib/new.rb", "")
      File.utime(Time.now + 1, Time.now + 1, "#{@root}/lib/new.rb")
    end
    assert_includes text, "written while they ran: lib/new.rb"
  end

  test "this run keeps one" do
    assert_includes Minitest.extensions, FailureLog
  end
end
