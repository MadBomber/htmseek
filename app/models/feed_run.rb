# One reading of a feed: what it had, what was new.
class FeedRun < ApplicationRecord
  belongs_to :feed
  has_many :articles, dependent: :nullify

  enum :state, %w[queued running finished failed].index_by(&:itself), default: "queued"
  scope :open, -> { where(state: %w[queued running]) }

  # After a restart: nobody reads these any more
  def self.release_interrupted
    running.find_each { it.fail_with("Interrupted by a restart") }
  end

  def open? = queued? || running?

  # Takes note of the feed's articles. One that is known already, from this feed
  # or another, is skipped; of the rest, as many as the feed allows begin to wait.
  #
  # @param found [Array<PubmedFeed::Article>] in the feed's order
  # @return [self]
  def take(found)
    transaction do
      known = Article.where(pmid: found.map(&:pmid)).index_by(&:pmid)
      fresh = found.reject { known.key?(it.pmid) }
      added = fresh.first(feed.article_limit).map { Article.from_feed(it, run: self) }
      note(known.values + added)
      new_here = added.size
      update!(found: found.size, present: known.size, added: new_here, left_over: fresh.size - new_here,
              state: "finished", error: nil, finished_at: Time.current)
    end
    self
  end

  def fail_with(message) = update!(state: "failed", error: message.to_s.truncate(300), finished_at: Time.current)

  private
    def note(articles)
      rows = articles.map { { feed_id:, article_id: it.id, created_at: Time.current } }
      FeedArticle.insert_all(rows, unique_by: %i[feed_id article_id]) if rows.any?
    end
end
