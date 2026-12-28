require "test_helper"

# What is wrong with one source is no matter of the others
class TickJobTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  setup do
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

  test "one that cannot even be begun is a failed reading, once an interval, and the import goes on" do
    make_document(1, source: @good)
    broken = ->(*) { raise IOError, "odd" }
    Source.stub(:due, -> { Source.where(id: [ @lost.id, @good.id ]).order(:id) }) do
      ReadSourceJob.stub(:perform_later, broken) { TickJob.perform_now }
    end

    assert_equal %w[failed failed], [ @lost, @good ].map { it.last_reading.state }
    assert_enqueued_jobs 1, only: ImportNextDocumentJob
  end

  test "an error before its reading is there is noted too, and it is not tried every minute" do
    @lost.define_singleton_method(:check) { |**| raise IOError, "odd" }
    @lost.check_in_turn

    assert_equal [ "failed", "It could not be begun: odd" ], @lost.last_reading.values.values_at(:state, :error)
    assert_equal [ @good.id ], Source.due.select_map(:id)
  end
end
