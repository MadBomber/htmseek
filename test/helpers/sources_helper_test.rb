require "test_helper"

class SourcesHelperTest < ActionView::TestCase
  test "a band says the document and its state" do
    assert_dom_equal %(<i class="band failed" title="Knee (failed)"></i>), band(Document.new(title: "Knee", state: "failed"))
    assert_includes band(Document.new(title: "x" * 200, state: "imported")), "#{"x" * 117}... (in HTMseek)"
  end

  test "ago says how long ago or how soon, with the exact time" do
    freeze_time do
      assert_match %r{<time datetime="[^"]+" title="[^"]+">3 minutes ago</time>}, ago(3.minutes.ago)
      assert_includes ago(2.hours.from_now), ">in about 2 hours</time>"
    end
    assert_equal "never", ago(nil)
    assert_equal "-", ago(nil, none: "-")
  end

  test "what one reading came to" do
    assert_equal "Waits to be read", reading_result(Reading.new(state: "queued"))
    assert_equal "Being read", reading_result(Reading.new(state: "running"))
    assert_equal "no", reading_result(Reading.new(state: "failed", error: "no"))
    assert_equal "1 document: nothing new, 1 already here", reading_result(Reading.new(state: "finished", found: 1, added: 0, left_over: 0, failed: 0))
    assert_equal "9 documents: 5 new, 1 already here, 3 left for the next time",
                 reading_result(Reading.new(state: "finished", found: 9, added: 5, left_over: 3, failed: 0))
    assert_equal "4 documents: 1 new, 1 already here, 1 of them changed, 2 could not be read (7: odd)",
                 reading_result(Reading.new(state: "finished", found: 4, added: 1, changed: 1, left_over: 0, failed: 2, error: "7: odd"))
    assert_equal "0 documents: nothing new, 0 already here. So many were missing that none was taken for gone",
                 reading_result(Reading.new(state: "finished", found: 0, added: 0, left_over: 0, failed: 0, held: true))
    assert_includes Reading.new(decision: "kept", decided_by: "ann@example.org").verdict, "ann@example.org said that the missing ones are not gone"
  end

  test "how far an enricher is" do
    coverage = Htmseek::Enriching::Work::Coverage
    assert_equal "3 of 5 documents, 1 waiting, 1 failed", coverage.new(documents: 5, done: 3, failed: 1, said: nil).to_s
    assert_equal "1 of 1 document", coverage.new(documents: 1, done: 1, failed: 0, said: nil).to_s
  end

  test "a source goes by the settings, or has a choice of its own" do
    source = Source.new(kind: "shelf", where: "main")
    assert_equal [ [ "As the settings say: replace", "" ], [ "keep a version", "keep a version" ], [ "replace", "replace" ] ], policy_choices(source, "when_changed")
    assert_match(/forgotten/, source.fate)
    source.when_deleted = "keep"
    assert_match(/kept/, source.fate)
  end
end
