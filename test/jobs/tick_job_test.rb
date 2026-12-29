require "test_helper"

# What is wrong with one source is no matter of the others
class TickJobTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  setup do
    Htmseek::Shelf.reset! # a test before it in this process may have left the shelf down
    @lost, @good = make_source("a", next_read_at: 2.minutes.ago), make_source("b", next_read_at: 1.minute.ago)
  end

  # Whatever the first source says of its place now
  def without_its_place(&)
    check = ->(where) { where == "a" ? [ "There is no such folder" ] : [] }
    @lost.plugin.stub(:check, check, &)
  end

  test "a source whose place is gone fails with the reason, and the other is read" do
    without_its_place do
      TickJob.perform_now
      assert_equal %w[queued queued], [ @lost, @good ].map { it.last_reading.state }
      perform_enqueued_jobs(only: ReadSourceJob)
    end
    failed = @lost.last_reading.refresh

    assert_equal "failed", failed.state
    assert_match(/There is no such folder/, failed.error)
    assert_equal "finished", @good.last_reading.refresh.state
    assert_empty Source.due
  end

  test "it can be read now, paused, let go on and renamed, but not be given another place that is none" do
    without_its_place do
      assert_equal "queued", @lost.check(trigger: "manual").state
      @lost.pause
      assert_predicate @lost.refresh, :paused?
      @lost.resume
      @lost.update(name: "Another name")
      refute_predicate @lost.refresh, :paused?
      @good.where = "a"
      refute_predicate @good, :valid?
    end
  end

  test "one that cannot be begun is one failed reading, at its own interval, and the other and the import go on" do
    make_document(1, source: @good)
    lost  = @lost.id
    whole = Source.instance_method(:begin_reading)
    Source.define_method(:begin_reading) { |trigger| id == lost ? raise(IOError, "odd") : whole.bind_call(self, trigger) }
    2.times { TickJob.perform_now }

    assert_equal [ [ "failed", "It could not be begun: odd" ] ], @lost.readings_dataset.select_map(%i[state error])
    assert_equal %w[queued], @good.readings_dataset.select_map(:state)
    assert_empty Source.due
    assert_enqueued_with job: ImportNextDocumentJob
  ensure
    Source.define_method(:begin_reading, whole)
    Source.send(:private, :begin_reading)
  end

  test "when the queue does not take the jobs, each source has a failed reading" do
    ReadSourceJob.stub(:perform_later, ->(*) { raise IOError, "odd" }) { TickJob.perform_now }
    assert_equal %w[failed failed], [ @lost, @good ].map { it.last_reading.state }
  end
end
