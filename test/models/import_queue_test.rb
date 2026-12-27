require "test_helper"

# What ImportQueue does today: one row that the jobs and the web server share
class ImportQueueTest < ActiveSupport::TestCase
  test "current makes the row on first use and keeps to it" do
    assert_difference("ImportQueue.count", 1) { ImportQueue.current }
    assert_no_difference("ImportQueue.count") { assert_equal ImportQueue.current, ImportQueue.current }
  end

  test "of several rows the one with the lowest id is current" do
    first = ImportQueue.create!(revision: 3)
    ImportQueue.create!(revision: 9)

    assert_equal first, ImportQueue.current
  end

  test "without a row the revision is 0, and asking makes none" do
    assert_no_difference("ImportQueue.count") { assert_equal 0, ImportQueue.revision }
  end

  test "changed! raises the revision by one, making the row if need be" do
    ImportQueue.changed!
    ImportQueue.changed!

    assert_equal 2, ImportQueue.revision
  end

  test "hold notes the trouble and the next try, five minutes on" do
    freeze_time do
      ImportQueue.hold("LM Studio does not answer")

      assert_equal [ "LM Studio does not answer", 5.minutes.from_now ], ImportQueue.current.then { [ it.trouble, it.retry_at ] }
    end
  end

  test "a long message is cut to 300 characters, and what is no text is made text" do
    ImportQueue.hold("x" * 400)
    assert_equal [ 300, "..." ], ImportQueue.current.trouble.then { [ it.size, it[-3..] ] }

    ImportQueue.hold(nil)
    assert_equal "", ImportQueue.current.trouble
    assert_predicate ImportQueue.current, :held?

    ImportQueue.hold(RuntimeError.new("gone"))
    assert_equal "gone", ImportQueue.current.trouble
  end

  test "a second hold starts the pause again" do
    ImportQueue.hold("one")
    travel 4.minutes
    ImportQueue.hold("two")
    travel 4.minutes

    assert_predicate ImportQueue.current, :held?
    assert_equal "two", ImportQueue.current.trouble
  end

  test "held until the moment of the next try, and not at it" do
    now   = Time.current
    queue = ImportQueue.new(retry_at: now)

    assert queue.held?(now - 1.second)
    refute queue.held?(now)
    refute queue.held?(now + 1.second)
    refute ImportQueue.new.held?
  end

  test "a trouble without a time to try again holds nothing" do
    refute ImportQueue.new(trouble: "old").held?
  end

  test "clear ends the hold and leaves the revision and the MeSH note" do
    ImportQueue.changed!
    ImportQueue.current.update!(mesh_note: "all there")
    ImportQueue.hold("gone")
    ImportQueue.clear

    assert_equal [ nil, nil, 1, "all there" ], ImportQueue.current.then { [ it.trouble, it.retry_at, it.revision, it.mesh_note ] }
  end
end
