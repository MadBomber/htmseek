require "test_helper"

class FeedsHelperTest < ActionView::TestCase
  test "the address on PubMed is made of a number whatever the feed said" do
    assert_equal "https://pubmed.ncbi.nlm.nih.gov/12/", pubmed_link(Article.new(pmid: "12"))
    assert_equal "https://pubmed.ncbi.nlm.nih.gov/0/", pubmed_link(Article.new(pmid: "javascript:alert(1)"))
  end

  test "a band says the article and its state" do
    assert_dom_equal %(<i class="band failed" title="Knee (failed)"></i>), band(Article.new(title: "Knee", state: "failed"))
    assert_includes band(Article.new(title: "x" * 200, state: "imported")), "#{"x" * 117}... (in the atlas)"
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
    assert_equal "Waits to be read", run_result(FeedRun.new(state: "queued"))
    assert_equal "Being read", run_result(FeedRun.new(state: "running"))
    assert_equal "no", run_result(FeedRun.new(state: "failed", error: "no"))
    assert_equal "1 article: nothing new, 1 already here", run_result(FeedRun.new(state: "finished", found: 1, added: 0, present: 1, left_over: 0))
    assert_equal "9 articles: 5 new, 1 already here, 3 left for the next time",
                 run_result(FeedRun.new(state: "finished", found: 9, added: 5, present: 1, left_over: 3))
  end
end
