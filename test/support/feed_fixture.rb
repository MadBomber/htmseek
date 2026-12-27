require "json"

# Feeds that the articles of the fixture came from (test/fixtures/feeds.json).
# They are invented. One article is in two feeds, one feed is paused, and one
# article waits.
module FeedFixture
  FILE = File.expand_path("../fixtures/feeds.json", __dir__)

  # Makes the feeds, inside the transaction of the test that asks for them
  #
  # @param db [Sequel::Database] with the fixture in it
  # @return [Array<Feed>]
  def self.load!(db = HTM.db)
    all = JSON.parse(File.read(FILE)).map do |row|
      pmids = row.delete("pmids")
      feed  = Feed.create!(url: "https://pubmed.ncbi.nlm.nih.gov/rss/search/#{row["token"]}/?limit=100", **row)
      Article.adopt(db, feed)
      feed.feed_articles.where.not(article_id: Article.where(pmid: pmids).select(:id)).delete_all
      feed.runs.create!(state: "finished", found: pmids.size, added: pmids.size, started_at: MemoryFixture::NOW - 3600, finished_at: MemoryFixture::NOW - 3540)
      feed
    end
    all.first.articles.create!(pmid: "99999999", title: "An article that waits", content: "Nobody has read it yet.")
    all
  end
end
