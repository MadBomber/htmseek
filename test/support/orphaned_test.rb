require "test_helper"

class OrphanedTest < ActiveSupport::TestCase
  # A copy of this process that watches the run, as a worker does
  def worker(run, last = -> { }, &then_what)
    fork do
      run.watch(code: 7, &last)
      then_what.call
      exit!(0)
    end
  end

  def ended(pid) = Timeout.timeout(10) { Process.wait2(pid).last.exitstatus }

  test "a worker ends when its run is gone, though another worker lives and though it waits for something" do
    run = Orphaned.new
    waiting, other = worker(run) { sleep }, worker(run) { sleep }
    run.gone!

    assert_equal [ 7, 7 ], [ waiting, other ].map { ended(it) }
  end

  test "it ends also when what it had left to do goes wrong" do
    run = Orphaned.new
    pid = worker(run, -> { raise NotImplementedError, "no browser" }) { $stderr.reopen(File::NULL) && sleep }
    run.gone!

    assert_equal 7, ended(pid)
  end

  test "while the run lives, a worker works and ends in its own way" do
    run = Orphaned.new
    assert_equal 0, ended(worker(run) { Thread.pass })
  end

  test "the workers of this run watch it" do
    assert_instance_of Orphaned, RUN
    assert_equal parallel_worker_id.present?, Thread.list.any? { it[:watches_the_run] }
  end
end
