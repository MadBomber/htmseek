require "test_helper"

# The states an article goes through, and taking over what a memory has
class ArticleStatesTest < ActiveSupport::TestCase
  setup { @feed = make_feed }

  def article(pmid, feed: @feed, **attributes)
    Article.create!(pmid: pmid.to_s, title: "T", content: "C", **attributes).tap { feed&.feed_articles&.create!(article: it) }
  end

  test "claim takes the oldest importable article and notes when it began" do
    article 1, feed: nil
    second = article(2, error: "old")
    article 3

    freeze_time do
      assert_equal second, Article.claim
      assert_equal [ "importing", Time.current, nil ], second.reload.then { [ it.state, it.started_at, it.error ] }
    end
  end

  test "claim gives nil when nothing is importable" do
    article 1, state: "failed"
    article 2, feed: make_feed("p", paused: true)

    assert_nil Article.claim
  end

  test "release_interrupted makes what was at work wait again" do
    at_work = article(1, state: "importing", attempts: 2)
    done    = article(2, state: "imported")

    assert_equal 1, Article.release_interrupted
    assert_equal [ "waiting", 2 ], at_work.reload.then { [ it.state, it.attempts ] }
    assert_predicate done.reload, :imported?
  end

  test "the ways out of an import" do
    one = article(1, state: "importing", attempts: 3)

    one.put_back("x" * 400)
    assert_equal [ "waiting", 300 ], [ one.state, one.error.size ]
    one.put_back
    assert_nil one.error
    one.fail_with(nil)
    assert_equal [ "failed", "" ], [ one.state, one.error ]
    one.retry
    assert_equal [ "waiting", nil, 0 ], [ one.state, one.error, one.attempts ]
    one.imported!(5)
    assert_equal [ "imported", 5, nil ], [ one.state, one.node_id, one.error ]
    assert_not_nil one.imported_at
  end

  test "its address is PubMed's" do
    assert_equal "https://pubmed.ncbi.nlm.nih.gov/77/", Article.new(pmid: "77").url
  end

  # Stands in for the Sequel dataset of the memories: any filter gives the same rows
  Memories = Struct.new(:rows) do
    def [](_table)
      self
    end
    def where(*)
      self
    end
    def select(*)
      self
    end
    def order(*)
      self
    end
    def all
      rows
    end
  end

  def row(id, pmid, **metadata)
    { id: id, content: "Memory #{id}", occurred_at: Time.new(2024, 3, 1), created_at: Time.new(2025, 1, id),
      metadata: { "source" => "pubmed", "pmid" => pmid, "title" => "Title #{id}", **metadata.transform_keys(&:to_s) } }
  end

  test "adopt takes over what is new, links what is here, and counts the new" do
    known = article(2, feed: nil)
    db    = Memories.new([ row(1, "1", enrichment: {}, robot_review: {}, journal: "J"), row(2, "2") ])

    assert_equal 1, Article.adopt(db, @feed)
    adopted = Article.find_by!(pmid: "1")
    assert_equal [ "imported", 1, "Title 1", "Memory 1", Date.new(2024, 3, 1), Time.new(2025, 1, 1) ],
                 adopted.then { [ it.state, it.node_id, it.title, it.content, it.published_on, it.imported_at ] }
    assert_equal %w[journal pmid source title], adopted.metadata.keys.sort
    assert_equal "waiting", known.reload.state
    assert_equal [ "1", "2" ], @feed.articles.order(:pmid).pluck(:pmid)
  end

  test "adopting again adds nothing" do
    db = Memories.new([ row(1, "1") ])
    Article.adopt(db, @feed)

    assert_no_difference([ "Article.count", "FeedArticle.count" ]) { assert_equal 0, Article.adopt(db, @feed) }
  end

  test "release_interrupted fails the readings that were running, not the queued ones" do
    running = @feed.runs.create!(state: "running")
    queued  = @feed.runs.create!

    FeedRun.release_interrupted
    assert_equal [ "failed", "Interrupted by a restart" ], running.reload.then { [ it.state, it.error ] }
    assert_predicate queued.reload, :queued?
  end
end
