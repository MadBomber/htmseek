require "test_helper"

# What ImportQueue does today: one row that the jobs and the web server share
class ImportQueueTest < ActiveSupport::TestCase
  test "current makes the row on first use and keeps to it" do
    assert_difference("ImportQueue.count", 1) { ImportQueue.current }
    assert_no_difference("ImportQueue.count") { assert_equal ImportQueue.current, ImportQueue.current }
  end

  test "of several rows the one with the lowest id is current" do
    first = ImportQueue.create!
    ImportQueue.create!

    assert_equal first, ImportQueue.current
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

  test "HTM's jobs wait as long as it is held" do
    ImportQueue.align
    refute_predicate ImportQueue.steps, :paused?
    ImportQueue.hold("gone")
    assert_predicate ImportQueue.steps, :paused?

    travel(6.minutes) { TickJob.perform_now }
    refute_predicate ImportQueue.steps, :paused?
    assert_equal "gone", ImportQueue.current.trouble
  end

  test "jobs that wait though the queue is not held, or go on though it is, are put right within a minute" do
    ImportQueue.steps.pause # a hold came while the end of another was written down
    TickJob.perform_now
    refute_predicate ImportQueue.steps, :paused?

    ImportQueue.hold("gone")
    ImportQueue.steps.resume
    TickJob.perform_now
    assert_predicate ImportQueue.steps, :paused?
  end

  test "they are put right also when a source cannot be checked" do
    ImportQueue.steps.pause
    Source.stub(:due, -> { raise IOError, "odd" }) { assert_raises(IOError) { TickJob.perform_now } }
    refute_predicate ImportQueue.steps, :paused?
  end

  test "a hold that comes while the trouble is forgotten stays" do
    ImportQueue.hold("old")
    travel 6.minutes
    Htmseek::Memory::Breakers.stub(:quiet?, -> { ImportQueue.hold("new") || true }) { ImportQueue.look }
    assert_equal [ "new", true ], ImportQueue.current.then { [ it.trouble, it.held? ] }
    assert_predicate ImportQueue.steps, :paused?
  end

  test "it is held when a model does not answer, and the trouble is forgotten when all do" do
    breakers = Htmseek::Memory::Breakers
    breakers.stub(:trouble, "no model") { 2.times { ImportQueue.look } }
    assert_equal "no model", ImportQueue.current.trouble

    travel 6.minutes
    breakers.stub(:quiet?, false) { ImportQueue.look }
    assert_equal "no model", ImportQueue.current.trouble
    ImportQueue.look
    assert_nil ImportQueue.current.trouble
  end

  test "clear ends the hold" do
    ImportQueue.hold("gone")
    ImportQueue.clear

    assert_equal [ nil, nil ], ImportQueue.current.then { [ it.trouble, it.retry_at ] }
  end

  # ── held by a person ──

  def ann = User.new(email_address: "ann@example.org")

  test "what a person holds stays held, whatever the jobs and the models do" do
    ImportQueue.hold_for(ann)
    quiet = Htmseek::Memory::Breakers
    [ -> { ImportQueue.align }, -> { ImportQueue.clear }, -> { ImportQueue.look }, -> { ImportQueue.forget_trouble }, -> { TickJob.perform_now },
      -> { quiet.stub(:trouble, "no model") { ImportQueue.look } }, -> { ImportQueue.hold("gone") && travel(6.minutes) && ImportQueue.look } ].each do |act|
      act.call
      assert_equal [ "ann@example.org", true, true ], ImportQueue.current.then { [ it.held_by, it.held?, ImportQueue.steps.paused? ] }
    end
  end

  test "it is still held after the jobs were started again, as it is written down" do
    ImportQueue.hold_for(ann)
    ImportQueue.steps.resume # whatever a new process begins with
    ImportQueue.find(ImportQueue.current.id).then { assert_predicate it, :held? }
    TickJob.perform_now
    assert_predicate ImportQueue.steps, :paused?
  end

  test "released it goes on, unless a model does not answer" do
    ImportQueue.hold_for(ann)
    ImportQueue.release
    assert_equal [ nil, false, false ], ImportQueue.current.then { [ it.held_by, it.held?, ImportQueue.steps.paused? ] }

    ImportQueue.hold("gone")
    ImportQueue.hold_for(ann)
    ImportQueue.release
    assert_equal [ true, "gone", true ], ImportQueue.current.then { [ it.held?, it.trouble, ImportQueue.steps.paused? ] }
  end

  test "nothing new is stored while a person holds it" do
    document = make_document(1)
    ImportQueue.hold_for(ann)
    2.times { ImportNextDocumentJob.perform_now }
    assert_equal "waiting", state_of(document)
  end

  test "who asks for a model at once is told that a person holds the work, but not who" do
    assert_no_difference("ImportQueue.count") { assert_nil ImportQueue.refusal }
    ImportQueue.hold("no server")
    assert_nil ImportQueue.refusal
    ImportQueue.hold_for(ann)
    assert_match(/\AAn administrator holds/, ImportQueue.refusal)
    assert_no_match(/@/, ImportQueue.refusal)
    ImportQueue.release
    assert_nil ImportQueue.refusal
  end

  test "the crew and the robots of the caretakers ask no model while a person holds the work" do
    collection = make_collection
    ImportQueue.hold_for(ann)
    Htmseek::Crew.stub(:start, -> { flunk "the crew began" }) do
      assert_equal ImportQueue.refusal, assert_raises(Htmseek::Crew::Refused) { Htmseek::Crew.for(collection).ask("Why?") { flunk "It is read for nothing." } }.message
    end
    robots = ->(*, **) { flunk "a robot was asked" }
    asker  = Htmseek::Caretakers::Proposals::Asker.new(Object.new, settings: {}, robots:)
    assert_equal ImportQueue.refusal, assert_raises(Htmseek::Caretakers::Proposals::Busy) { asker.ask("tag_curator", "a", nil) }.message
  end
end
