require "test_helper"

class FeedsControllerTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  URL = "https://pubmed.ncbi.nlm.nih.gov/rss/search/abc/?limit=100"

  setup { sign_in }

  test "a new feed is read at once" do
    assert_enqueued_with(job: CheckFeedJob) { post feeds_path, params: { feed: { name: "Sleep", url: URL, interval_hours: 24, article_limit: 10 } } }
    follow_redirect!
    assert_select "h1", "Sleep"
    assert_select "td", /Waits to be read/
  end

  test "a wrong address is explained" do
    post feeds_path, params: { feed: { name: "Sleep", url: "https://example.org/rss", interval_hours: 24, article_limit: 10 } }
    assert_response :unprocessable_content
    assert_select ".errors li", /must be a PubMed search feed/
  end

  test "the dashboard shows each feed and what became of its articles" do
    feed = make_feed
    %w[imported waiting failed importing].each_with_index { |state, n| feed.feed_articles.create!(article: Article.create!(pmid: n.to_s, title: "<b>T#{n}</b>", content: "x", state:, started_at: Time.current, error: "why")) }
    feed.runs.create!.fail_with("PubMed could not be read")
    [ feeds_path, feed_path(feed), edit_feed_path(feed) ].each { get(it) && assert_response(:success) }
    get feeds_path
    assert_select ".last.bad", /PubMed could not be read/
    assert_no_match "<b>T", response.body
  end

  test "pause, go on, try again, remove" do
    feed = make_feed
    post feed_pause_path(feed)
    assert_predicate feed.reload, :paused?
    delete feed_pause_path(feed)
    assert_not feed.reload.paused?
    failed = Article.create!(pmid: "1", title: "T", content: "x", state: "failed", attempts: 3).tap { feed.feed_articles.create!(article: it) }
    post feed_retry_path(feed)
    assert_equal [ "waiting", 0 ], failed.reload.then { [ it.state, it.attempts ] }
    delete feed_path(feed)
    assert_empty Feed.all
  end
end
