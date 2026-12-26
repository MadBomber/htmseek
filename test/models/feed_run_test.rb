require "test_helper"

class FeedRunTest < ActiveSupport::TestCase
  def take(feed, *pmids) = feed.runs.create!.take(PubmedFeed.parse(feed_xml(*pmids)))

  test "an article that another feed brought is skipped, and belongs to both" do
    one, two = make_feed("a"), make_feed("b")
    take(one, 1, 2)
    run = take(two, 2, 3)

    assert_equal [ 2, 1, 1, 0 ], [ run.found, run.present, run.added, run.left_over ]
    assert_equal %w[1 2 3], Article.order(:pmid).pluck(:pmid)
    assert_equal [ one, two ], Article.find_by(pmid: "2").feeds.order(:id).to_a
    assert run.finished?
  end

  test "what is above the limit comes with the next reading" do
    feed = make_feed(article_limit: 2)
    first = take(feed, 1, 2, 3)
    second = take(feed, 1, 2, 3)
    assert_equal [ 2, 1 ], [ first.added, first.left_over ]
    assert_equal [ 1, 0 ], [ second.added, second.left_over ]
  end

  test "reading the same feed again changes nothing" do
    feed = make_feed
    take(feed, 1)
    assert_no_difference([ "Article.count", "FeedArticle.count" ]) { take(feed, 1) }
  end
end
