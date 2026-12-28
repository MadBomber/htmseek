require "test_helper"

class RunTest < ActiveSupport::TestCase
  NOON = Time.local(2026, 7, 15, 12, 20)

  def add(ago, outcome: "done", step: "tags", seconds: 1.0, about: {}, now: NOON)
    Run.create(job: "GenerateTagsJob", step:, outcome:, seconds:, about: Sequel.pg_jsonb(about), finished_at: now - ago)
  end

  def day(name = "24h") = Run::Span.of(name, now: NOON)

  test "a span is 24 hours or 7 days, the last of them not over, and 24 hours for whatever else is asked" do
    assert_equal [ 24, Time.local(2026, 7, 14, 13), Time.local(2026, 7, 15, 12) ], day.starts.then { [ it.size, it.first, it.last ] }
    assert_equal [ 7, Time.local(2026, 7, 9), Time.local(2026, 7, 15) ], day("7d").starts.then { [ it.size, it.first, it.last ] }
    assert_equal "24h", day("<b>").name
    assert_equal [ "2026-07-15T12", "12:00", "2026-07-15", "Jul 15" ], [ day, day("7d") ].flat_map { |span| [ span.key(NOON), span.label(NOON) ] }
  end

  test "a time of a span is found by its key" do
    assert_equal Time.local(2026, 7, 14, 23)...Time.local(2026, 7, 15), day.times("2026-07-14T23")
    assert_equal Time.local(2026, 7, 14)...Time.local(2026, 7, 15), day("7d").times("2026-07-14")
    assert_operator day.times("2026-07-15T12"), :cover?, NOON
    assert_nil day.times("nonsense")
  end

  test "the runs of each hour and day are counted by what came of them" do
    add(0)
    2.times { add(21.minutes, outcome: "failed") }
    add(3.hours, outcome: "again")
    add(30.hours)

    hours = Run.by_time(day).reject { |_, counts| counts.empty? }.transform_keys(&:hour)
    assert_equal({ 9 => { "again" => 1 }, 11 => { "failed" => 2 }, 12 => { "done" => 1 } }, hours)
    assert_equal [ {}, {}, {}, {}, {}, { "done" => 1 }, { "done" => 1, "failed" => 2, "again" => 1 } ], Run.by_time(day("7d")).values
  end

  test "the time of a step is the median of what was done, for each memory or document" do
    [ 1, 2, 90 ].each { add(1.hour, seconds: it) }
    add(1.hour, seconds: 500, outcome: "failed")
    add(1.hour, seconds: 40, step: "embedding", about: { nodes: [ 1, 2, 3, 4 ] })
    add(1.hour, seconds: 9, step: nil)
    add(2.days, seconds: 500)

    assert_equal({ "tags" => 2.0, "embedding" => 10.0 }, Run.median_by_step(day))
  end

  test "what is older than the settings want is cleared, in slices" do
    now = Time.current
    assert_nil Run.since
    3.times { add(9.days, now:) }
    kept = add(7.days, now:)
    assert_equal 3, stub_slice(2) { Run.clear_old }
    assert_equal [ kept.id ], Run.select_map(:id)
    assert_in_delta 7.days.ago, Run.since, 5
  end

  test "it knows what it was about" do
    assert_equal [ [ 7 ], [] ], add(0, about: { nodes: [ 7 ] }).refresh.then { [ it.numbers("nodes"), it.numbers("documents") ] }
  end

  def stub_slice(size)
    before = Run::SLICE
    silence_warnings { Run.const_set(:SLICE, size) }
    yield
  ensure
    silence_warnings { Run.const_set(:SLICE, before) }
  end
end
