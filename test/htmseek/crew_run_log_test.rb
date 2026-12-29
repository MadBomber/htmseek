require "test_helper"
require "tmpdir"

# The log of the crew's runs is one file for every process that answers questions
class CrewRunLogTest < ActiveSupport::TestCase
  RunLog = Htmseek::Crew::RunLog
  AT     = { input: '"What helps?"', result: nil, error_class: nil, error_message: nil, started_at: "2026-01-01T12:00:00Z", finished_at: "2026-01-01T12:00:01Z", duration_ms: 1.0 }.freeze

  setup    { @path = File.join(Dir.mktmpdir, "audit.db") }
  teardown { FileUtils.remove_entry(File.dirname(@path)) }

  # Another process that is writing to the file, until the block has had a moment to meet it
  def while_another_writes
    other = SQLite3::Database.new(@path)
    other.transaction(:immediate)
    done = Thread.new { sleep(0.3) && other.commit }
    yield
  ensure
    done.join
    other.close
  end

  test "a run that is written down while another process writes waits for it, and is not lost" do
    log = RunLog.open(@path)
    while_another_writes { assert_nothing_raised { log.record_network_run(run_id: "r", network_name: "some_crew", **AT) } }

    assert_equal [ "r" ], RunLog.open(@path).network_runs.map { it[:run_id] }
  end

  test "the log that robot_lab opens itself refuses at once, which is why it is not used" do
    log = RobotLab::Audit::EventLog.new(db_path: @path)
    while_another_writes { assert_raises(SQLite3::BusyException) { log.record_network_run(run_id: "r", network_name: "some_crew", **AT) } }
  end

  test "it does not wait for ever for a writer that does not end" do
    other = SQLite3::Database.new(@path)
    log   = RunLog.open(@path, wait: 50)
    other.transaction(:immediate)

    assert_raises(SQLite3::BusyException) { log.record_network_run(run_id: "r", network_name: "some_crew", **AT) }
    assert_operator RunLog::WAIT, :<=, 10_000
  ensure
    other.close
  end

  test "the log of the application is opened so" do
    was, RobotLab::Audit::Hook.event_log = RobotLab::Audit::Hook.event_log, nil
    stub_const(RunLog, :PATH, @path) { assert_instance_of RunLog::Waiting, RunLog.log }
  ensure
    RobotLab::Audit::Hook.event_log = was
  end
end
