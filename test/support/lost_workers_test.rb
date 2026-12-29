require "test_helper"

class LostWorkersTest < ActiveSupport::TestCase
  Server = ActiveSupport::Testing::Parallelization::Server

  # What the tests of a run report to
  class Heard
    include MonitorMixin
    attr_reader :results

    def initialize
      super
      @results = []
    end

    def prerecord(*) = nil
    def record(result) = @results << result
  end

  class SomeTest < Minitest::Test
    def self.runnable_methods = [] # not of this run
    def test_one = nil
    def test_two = nil
  end

  # A process that is a worker for the server, and ends as the block says
  def worker(server, id)
    pid = fork { yield || exit!(0) }
    server.start_worker(id, pid)
    pid
  end

  def shut_down(server) = Timeout.timeout(10) { server.shutdown }

  # The queue hands out what it is given by reference, as it does to the workers of a run
  setup    { @service = DRb.start_service("drbunix:") }
  teardown { @service.stop_service }

  test "Rails still keeps its workers and its queue where this reaches for them" do
    pool = ActiveSupport::Testing::Parallelization.allocate
    assert_equal [ LostWorkers::Pool, LostWorkers::Queue ], [ pool.class, Server ].map { |one| one.ancestors.take_while { it != one }.first }
    assert_includes Server.new.instance_variables, :@queue
    assert_equal %i[active_workers? remove_dead_workers shutdown start_worker], %i[active_workers? remove_dead_workers shutdown start_worker].select { Server.method_defined?(it) }
    source = File.read(ActiveSupport::Testing::Parallelization.instance_method(:shutdown).source_location.first)
    assert_match(/@worker_pool = @worker_count\.times\.map/, source)
    assert_match(/@queue_server = Server\.new/, source)
  end

  test "a worker that was killed does not keep the run from ending, and the test it had is an error" do
    server, heard = Server.new, Heard.new
    server << [ SomeTest, "test_one", heard ]
    server.pop # the worker has it
    pid = worker(server, "a") { sleep }
    LostWorkers.watch([ pid ], server)
    Process.kill(:KILL, pid)
    shut_down(server)

    assert_equal [ [ "test_one", "RuntimeError: result not reported" ] ], heard.results.map { [ it.name, it.failures.first.message.lines.first.strip ] }
  end

  test "when every worker is gone, the tests that are left are errors and none is passed" do
    server, heard = Server.new, Heard.new
    %w[test_one test_two].each { server << [ SomeTest, it, heard ] }
    pids = [ worker(server, "a") { sleep }, worker(server, "b") { sleep } ]
    LostWorkers.watch(pids, server)
    pids.each { Process.kill(:KILL, it) }
    shut_down(server)

    assert_equal %w[test_one test_two], heard.results.map(&:name).sort
    assert(heard.results.all? { it.error? && it.failures.first.message.include?(LostWorkers::NOBODY) })
  end

  # Rails fills the queue while the workers begin: they can all be gone before it has
  test "what comes to the queue after the last worker is gone is an error at once, and the run ends" do
    server, heard = Server.new, Heard.new
    pid = worker(server, "a") { nil }
    LostWorkers.watch([ pid ], server).each(&:join)
    %w[test_one test_two].each { server << [ SomeTest, it, heard ] }
    shut_down(server)

    assert_equal %w[test_one test_two], heard.results.map(&:name).sort
    assert(heard.results.all? { it.failures.first.message.include?(LostWorkers::NOBODY) })
  end

  test "and what is still there when the run is shut down, too" do
    server, heard = Server.new, Heard.new
    LostWorkers.watch([ worker(server, "a") { nil } ], server).each(&:join)
    server.instance_variable_get(:@queue) << [ SomeTest, "test_one", heard ] # as if it had come in between
    shut_down(server)

    assert_equal %w[test_one], heard.results.map(&:name)
  end

  test "one worker that is gone leaves the tests to the others" do
    server, heard = Server.new, Heard.new
    server << [ SomeTest, "test_one", heard ]
    gone, there = worker(server, "a") { nil }, worker(server, "b") { sleep }
    watching = LostWorkers.watch([ gone, there ], server)
    watching.first.join

    assert_equal 1, server.instance_variable_get(:@queue).size
    assert_empty heard.results
  ensure
    Process.kill(:KILL, there)
    watching.each(&:join) # before the queue's service is gone
  end

  test "workers that have not begun yet are waited for, as Rails does" do
    server, heard = Server.new, Heard.new
    server << [ SomeTest, "test_one", heard ]
    assert_raises(Timeout::Error) { Timeout.timeout(0.3) { server.shutdown } }
    assert_empty heard.results
  end
end
