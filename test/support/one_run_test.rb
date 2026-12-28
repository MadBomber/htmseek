require "test_helper"
require "tmpdir"

class OneRunTest < ActiveSupport::TestCase
  URL = ENV.fetch("HTM_DATABASE__URL")

  setup    { @folder = Pathname(Dir.mktmpdir) }
  teardown { FileUtils.remove_entry(@folder) }

  def checkout = OneRun::Checkout.new(@folder.join("test_run.lock"))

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

  test "this run has the database, also after a while" do
    GC.start
    error = assert_raises(OneRun::Taken) { OneRun::Database.new(URL).claim! }
    assert_match(/process #{Process.pid}\) uses the database #{HTM.config.actual_database_name}\./, error.message)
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
