require "test_helper"
require "tmpdir"

class OneRunTest < ActiveSupport::TestCase
  URL = ENV.fetch("HTM_DATABASE__URL")

  setup    { @folder = Pathname(Dir.mktmpdir) }
  teardown { FileUtils.remove_entry(@folder) }

  def checkout = OneRun::Checkout.new(@folder.join("test_run.lock"))

  # The process that began the run: this one, or the one that this worker is a copy of
  def run_process = ActiveSupport::TestCase.parallel_worker_id ? Process.ppid : Process.pid

  # Another process that has a lock, and is killed
  #
  # @param claim [String] Ruby that takes it
  def killed_after(claim)
    IO.popen([ RbConfig.ruby, "-ractive_support/all", "-r#{Rails.root.join("test/support/one_run")}", "-e", "#{claim}; $stdout.puts :has; $stdout.flush; sleep" ]) do |other|
      assert_equal "has\n", other.gets
      yield other.pid
      Process.kill(:KILL, other.pid)
    end
  end

  test "a second run in the checkout is refused at once, and told who is there" do
    first = checkout.tap(&:claim!)
    assert_match(/process #{Process.pid}\) uses this checkout/, assert_raises(OneRun::Taken) { checkout.claim! }.message)
    first.release
    assert_nothing_raised { checkout.tap(&:claim!).release }
  end

  # The database of the service name, whichever worker asks: its own is another one, and is the run's with it
  test "this run has the database, also after a while" do
    GC.start
    error = assert_raises(OneRun::Taken) { OneRun::Database.new(URL).claim! }
    assert_match(/process #{run_process}\) uses the database #{URL[%r{[^/]+\z}]}\./, error.message)
  end

  test "a worker that ends does not take the database from the run, and has it while it lives" do
    stub_const(OneRun::Database, :KEY, OneRun::Database::KEY + 2) do
      run = OneRun::Database.new(URL).tap(&:claim!)
      Process.wait(fork { run.shared! && run.release || exit! }) # what a process does as it ends, and nothing else of this one
      assert_not free?, "the worker's end let go of the run's lock"

      IO.popen("-") do |worker| # a copy of this process, as a worker is
        worker || (run.shared! && $stdout.puts(:has).nil? && $stdout.flush && sleep)
        assert_equal "has\n", worker.gets
        run.shared!.close # the run is gone without a word, as when it is killed
        assert_not free?, "the worker lives, and the lock was let go"
        Process.kill(:KILL, worker.pid)
      end
      assert_nothing_raised { Timeout.timeout(10) { Thread.pass until free? } }
    end
  end

  # Ruby would close it when it tidies up, some tests later, and by then the number is that of another
  # connection of the worker: "Bad file descriptor" in whatever test asks the database next
  test "nothing of Ruby's closes the number that the run's line had" do
    stub_const(OneRun::Database, :KEY, OneRun::Database::KEY + 3) do
      run    = OneRun::Database.new(URL).tap(&:claim!)
      number = run.instance_variable_get(:@connection).socket
      run.shared!.close
      owners = ObjectSpace.each_object(IO).select { !it.closed? && it.fileno == number && it.autoclose? }
      run.release
      assert_empty owners
    end
  end

  test "and the checkout" do
    assert_raises(OneRun::Taken) { OneRun::Checkout.new(Rails.root.join("tmp/test_run.lock")).claim! }
  end

  test "a run that was killed leaves the checkout free" do
    killed_after("$held = OneRun::Checkout.new(#{@folder.join("test_run.lock").to_s.inspect}).tap(&:claim!)") do |pid|
      assert_match(/process #{pid}\)/, assert_raises(OneRun::Taken) { checkout.claim! }.message)
    end
    assert_nothing_raised { checkout.tap(&:claim!).release }
  end

  # Another key, as this run has the lock itself. PostgreSQL sees that a process is gone when it reads from it, a moment later
  test "a run that was killed leaves the database free" do
    stub_const(OneRun::Database, :KEY, OneRun::Database::KEY + 1) do
      killed_after("OneRun::Database.send(:remove_const, :KEY); OneRun::Database::KEY = #{OneRun::Database::KEY}; $held = OneRun::Database.new(#{URL.inspect}).tap(&:claim!)") do |pid|
        assert_match(/process #{pid}\)/, assert_raises(OneRun::Taken) { OneRun::Database.new(URL).claim! }.message)
      end
      assert_nothing_raised { Timeout.timeout(10) { Thread.pass until free? } }
    end
  end

  private
    def free?
      OneRun::Database.new(URL).tap(&:claim!).release || true
    rescue OneRun::Taken
      false
    end
end
