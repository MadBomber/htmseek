require "test_helper"

class ApplicationJobTest < ActiveSupport::TestCase
  test "jobs of a class that is gone are discarded, the others wait" do
    old = SolidQueue::Job.enqueue(TickJob.new)
    old.update_columns(class_name: "ImportNextArticleJob")
    new = SolidQueue::Job.enqueue(TickJob.new)

    assert_equal [ 1, 0 ], [ ApplicationJob.discard_unknown, ApplicationJob.discard_unknown ]
    assert_equal [ new.id ], SolidQueue::Job.ids
    assert_equal [ new.id ], SolidQueue::ReadyExecution.pluck(:job_id)
  end
end
