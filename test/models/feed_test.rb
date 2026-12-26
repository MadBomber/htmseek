require "test_helper"

class FeedTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  test "only a PubMed search feed is an address" do
    [ "http://pubmed.ncbi.nlm.nih.gov/rss/search/abc/", "https://evil.example/rss/search/abc/", "https://pubmed.ncbi.nlm.nih.gov.evil.example/rss/search/abc/",
      "https://pubmed.ncbi.nlm.nih.gov@127.0.0.1/rss/search/abc/", "https://pubmed.ncbi.nlm.nih.gov/rss/search/abc/\nhttp://127.0.0.1", "" ].each do |url|
      assert_not Feed.new(name: "x", url:).valid?, url.inspect
    end
    assert Feed.new(name: "x", url: "https://pubmed.ncbi.nlm.nih.gov/rss/search/1Fak-_x/?limit=15&fc=2026").valid?
  end

  test "the same search is one feed, whatever follows it" do
    make_feed("abc")
    assert_not Feed.new(name: "again", url: "https://pubmed.ncbi.nlm.nih.gov/rss/search/abc/?limit=5&fc=9").valid?
  end

  test "a check is not begun twice, and plans the next" do
    feed = make_feed(interval_hours: 6)
    freeze_time do
      run = nil
      assert_enqueued_jobs(1, only: CheckFeedJob) { run = feed.check }
      assert_no_enqueued_jobs(only: CheckFeedJob) { assert_equal run, feed.check }
      assert_equal 6.hours.from_now, feed.next_check_at
    end
  end

  test "due are the feeds whose time has come and that are not paused" do
    due = make_feed("a", next_check_at: 1.minute.ago)
    make_feed("b", next_check_at: 1.minute.ago, paused: true)
    make_feed("c", next_check_at: 1.minute.from_now)
    assert_equal [ due ], Feed.due.to_a
  end

  test "a removed feed leaves its articles, but not those that only it was waiting for" do
    one, two = make_feed("a"), make_feed("b")
    done, mine, shared = %w[1 2 3].map { Article.create!(pmid: it, title: it, content: it) }
    done.imported!(5)
    [ done, mine, shared ].each { one.feed_articles.create!(article: it) }
    two.feed_articles.create!(article: shared)
    one.remove
    assert_equal [ done, shared ], Article.order(:id).to_a
  end
end
