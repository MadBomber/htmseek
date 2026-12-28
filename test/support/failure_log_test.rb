require "test_helper"
require "tmpdir"

class FailureLogTest < ActiveSupport::TestCase
  setup    { @root = Dir.mktmpdir }
  teardown { FileUtils.remove_entry(@root) }

  # As Minitest makes them
  def result(name, *failures) = Minitest::Result.new(name).tap { it.klass, it.failures = "SomeTest", failures }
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
