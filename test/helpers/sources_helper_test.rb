require "test_helper"

class SourcesHelperTest < ActionView::TestCase
  test "a band says the document and its state" do
    assert_dom_equal %(<i class="band failed" data-tip="Knee (failed)" tabindex="0"></i>), band(Document.new(title: "Knee"), "failed")
    assert_dom_equal %(<i class="band failed" data-tip="Knee (failed)"></i>), band(Document.new(title: "Knee"), "failed", reach: false), "in a strip of hundreds the Tab key does not stop at each"
    assert_includes band(Document.new(title: "x" * 200), "done"), "#{"x" * 117}... (in HTMseek)"
  end

  test "a step is a line with a part for each state that has documents" do
    step = Pipeline::Tally.new(name: "tags", title: "Tags", waiting: 1, done: 3, failed: 0)
    assert_dom_equal %(<div class="share" role="img" aria-label="3 done, 1 waiting"><i class="done" style="flex-grow: 3"></i><i class="waiting" style="flex-grow: 1"></i></div>), share(step)
    assert_equal 4, step.total
  end

  test "ago says how long ago or how soon, with the exact time" do
    freeze_time do
      assert_match %r{\A<time datetime="[^"]+" data-tip="([^"]+)">3 minutes ago<span class="sr"> \(\1\)</span></time>\z}, ago(3.minutes.ago)
      assert_no_match(/tabindex/, ago(3.minutes.ago), "it stands in links and in every row of a table: the Tab key passes it by")
      assert_includes ago(2.hours.from_now), ">in about 2 hours<span"
    end
    assert_equal "never", ago(nil)
    utc = Time.utc(2026, 7, 1, 12)
    assert_includes ago(utc.in_time_zone("UTC")), l(utc.getlocal, format: :long), "in the zone of the server, whoever wrote it down"
    assert_equal "-", ago(nil, none: "-")
  end

  # A reading that is over, as its row has it
  def finished(**counts) = Reading.new(state: "finished", found: 0, added: 0, left_over: 0, skipped: 0, failed: 0, **counts)

  test "what was not taken is asked for again when its time comes, a doubt at once" do
    freeze_time do
      assert_includes next_try(Refusal.new(next_try_at: 2.hours.from_now)), "in about 2 hours"
      assert_equal [ "at the next reading" ] * 2, [ nil, 1.hour.ago ].map { next_try(Refusal.new(next_try_at: it)) }
    end
  end

  test "what one reading came to" do
    assert_equal "Waits to be read", reading_result(Reading.new(state: "queued"))
    assert_equal "Being read", reading_result(Reading.new(state: "running"))
    assert_equal "no", reading_result(Reading.new(state: "failed", error: "no"))
    assert_equal "1 document: nothing new, 1 already here", reading_result(finished(found: 1, added: 0, left_over: 0, failed: 0))
    assert_equal "9 documents: 5 new, 1 already here, 3 left for the next time",
                 reading_result(finished(found: 9, added: 5, left_over: 3, failed: 0))
    assert_equal "4 documents: 1 new, 1 already here, 1 of them changed, 2 could not be read (7: odd)",
                 reading_result(finished(found: 4, added: 1, changed: 1, left_over: 0, failed: 2, error: "7: odd"))
    assert_equal "0 documents: nothing new, 0 already here. Some were missing, and none was taken for gone until somebody says so",
                 reading_result(finished(found: 0, added: 0, left_over: 0, failed: 0, held: true))
    assert_equal "3 documents: nothing new, 1 already here, 2 not taken", reading_result(finished(found: 3, skipped: 2))
    assert_includes Reading.new(decision: "kept", decided_by: "ann@example.org").verdict, "ann@example.org said that the missing ones are not gone"
  end

  test "how far an enricher is" do
    coverage = Htmseek::Enriching::Work::Coverage
    assert_equal "3 of 5 documents, 1 waiting, 1 failed", coverage.new(documents: 5, done: 3, failed: 1, said: nil).to_s
    assert_equal "1 of 1 document", coverage.new(documents: 1, done: 1, failed: 0, said: nil).to_s
  end

  test "a source goes by the settings, or has a choice of its own" do
    source = Source.new(kind: "shelf", where: "main")
    assert_match(/forgotten/, source.fate)
    source.own_settings = { when_deleted: "keep" }
    assert_match(/kept/, source.fate)
  end
end
