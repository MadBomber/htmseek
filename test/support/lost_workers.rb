require "active_support/testing/parallelization"

# A worker that is killed while the tests run. Rails looks for dead workers once, before it waits
# for the others, and then waits for all that began: a run with a killed worker never ended, and
# kept the locks of OneRun for as long.
#
# So the process that began the run waits for the end of each worker, and takes one that ended
# without saying so off the list. The test it had is reported by Rails as an error, "result not
# reported". When no worker is left, the tests that nobody ran are errors too, so that the run
# ends and none of them is taken for passed.
#
# This is a part of Rails that is not meant to be built on (ActiveSupport::Testing::Parallelization
# and its Server): LostWorkersTest says when it has changed.
module LostWorkers
  NOBODY = "not run: every worker of the test run was gone".freeze

  # The workers of a run: watched from the moment they are there
  module Pool
    def start
      super
      LostWorkers.watch(@worker_pool, @queue_server)
    end
  end

  # The queue they take their tests from
  module Queue
    # No worker is left. Rails goes on filling the queue while the workers begin, so what comes
    # after this is nobody's either
    #
    # @return [void]
    def nobody!
      @nobody = true
      abandon
    end

    def <<(test)
      super.tap { abandon if @nobody }
    end

    # Rails waits here until the queue is empty
    def shutdown
      abandon if @nobody
      super
    end

    # Takes what is left out of the queue and reports each test as an error
    #
    # @return [void]
    def abandon
      until @queue.empty?
        klass, name, reporter = @queue.pop(true)
        result = Minitest::Result.from(klass.new(name))
        result.failures << Minitest::UnexpectedError.new(RuntimeError.new(NOBODY).tap { it.set_backtrace([ "" ]) })
        reporter.synchronize { reporter.record(result) }
      end
    rescue ThreadError
      nil # another took the last one
    end
  end

  # Waits for the end of each process, however it ends
  #
  # @param pids [Array<Integer>] of the workers
  # @param server [ActiveSupport::Testing::Parallelization::Server]
  # @return [Array<Thread>] one for each
  def self.watch(pids, server)
    left, count = pids.size, Mutex.new
    pids.map do |pid|
      Thread.new do
        ended(pid)
        server.remove_dead_workers([ pid ])
        server.nobody! if count.synchronize { (left -= 1).zero? }
      end
    end
  end

  # @return [void] when the process is gone
  def self.ended(pid)
    Process.wait(pid)
  rescue Errno::ECHILD
    nil # somebody else has waited for it
  end
end

ActiveSupport::Testing::Parallelization.prepend(LostWorkers::Pool)
ActiveSupport::Testing::Parallelization::Server.prepend(LostWorkers::Queue)
