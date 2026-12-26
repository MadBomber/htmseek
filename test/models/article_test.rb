require "test_helper"

class ArticleTest < ActiveSupport::TestCase
  def waiting(feed, pmid) = Article.create!(pmid:, title: pmid, content: pmid).tap { feed.feed_articles.create!(article: it) }

  test "the oldest is claimed first, and only once" do
    feed = make_feed
    first, second = waiting(feed, "1"), waiting(feed, "2")
    assert_equal [ first, second, nil ], Array.new(3) { Article.claim }
    assert first.reload.importing?
  end

  test "an article waits while all its feeds are paused" do
    paused, going = make_feed("a", paused: true), make_feed("b")
    article = waiting(paused, "1")
    assert_nil Article.claim
    going.feed_articles.create!(article:)
    assert_equal article, Article.claim
  end

  test "articles a stopped process left are waiting again" do
    waiting(make_feed, "1") && Article.claim
    Article.release_interrupted
    assert_equal 1, Article.importable.count
  end
end
