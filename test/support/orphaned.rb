# A worker whose run was killed. It would wait for ever: what it asks the process that began the
# run goes over lines that the other workers have open as well, since each is a copy of that
# process, so none of them is told that nobody is there. As long as they wait, the locks of
# OneRun are held.
#
# So the run has one more line that only it can write to and never does. A worker reads from it,
# which ends when the run does, however that is, and ends itself.
class Orphaned
  # In the process that begins the run, before it has workers
  def initialize
    @alive, @run = IO.pipe
  end

  # In a worker: gives up its copy of the run's end, and waits beside the tests for the run's own
  #
  # @param code [Integer] that the process ends with
  # @yield when the run is gone: what is left to do. Whatever comes of it, the process ends at once,
  #   since to end in the usual way is to ask the run
  #
  # A worker that ends in its own way ends this thread with it, before anything was read: that is
  # not the run's end, and the worker's own word for how it ended stands.
  #
  # @return [Thread]
  def watch(code: 1, &last)
    @run.close
    Thread.new do
      Thread.current[:watches_the_run] = true
      @alive.read
      leave(code, &last)
    end
  end

  # The run ends; for the tests, where it does not die for it
  def gone! = @run.close

  private
    def leave(code)
      yield
    ensure
      exit!(code)
    end
end
