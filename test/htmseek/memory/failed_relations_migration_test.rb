require "test_helper"
require Rails.root.join("db/htmseek/00070_relations_that_failed_are_not_done.rb").to_s

# Migration 00070 puts right what 00051 took for granted
class FailedRelationsMigrationTest < ActiveSupport::TestCase
  test "relations that failed are not done, and can be tried again" do
    failed, fine = remember_document(1), remember_document(2)
    @collection.within { HTM::StepFailures.record([ failed.node_id ], :relationships, HTM::ValidationError.new("odd")) }
    assert_equal %w[done done], [ failed, fine ].map { state_of(it) }

    RelationsThatFailedAreNotDone.new(HTM.db).up
    assert_equal %w[failed done], [ failed, fine ].map { state_of(it) }
    without_models { assert_equal 1, Pipeline::Failures.new(@collection, @collection.documents_dataset).retry }
    assert_equal "waiting", state_of(failed)
  end
end
