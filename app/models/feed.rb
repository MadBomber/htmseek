# A saved PubMed search, read as RSS on a schedule.
class Feed < ApplicationRecord
  INTERVALS = { "every 6 hours" => 6, "every 12 hours" => 12, "every day" => 24, "every 3 days" => 72, "every week" => 168 }.freeze
  # Only PubMed's own search feeds are read, so that an address typed here
  # cannot make the server ask anything else
  ADDRESS = %r{\Ahttps://pubmed\.ncbi\.nlm\.nih\.gov/rss/search/([\w-]+)/?(?:\?[^\s#]*)?\z}

  has_many :runs, class_name: "FeedRun", dependent: :destroy
  has_many :feed_articles, dependent: :delete_all
  has_many :articles, through: :feed_articles

  normalizes :name, :url, with: -> { it.strip }
  before_validation { self.token = url.to_s[ADDRESS, 1] }

  validates :name, presence: true, length: { maximum: 80 }
  validates :url, format: { with: ADDRESS, message: "must be a PubMed search feed, such as https://pubmed.ncbi.nlm.nih.gov/rss/search/…" }
  validates :token, uniqueness: { message: "belongs to a search that is already here" }, allow_nil: true
  validates :interval_hours, inclusion: { in: INTERVALS.values }
  validates :article_limit, numericality: { only_integer: true, in: 1..200 }

  scope :active, -> { where(paused: false) }
  scope :due, ->(now = Time.current) { active.where(next_check_at: ..now) }

  # Starts reading the feed, unless that is going on already
  #
  # @param trigger [String] "schedule" or "manual"
  # @return [FeedRun]
  def check(trigger: "schedule")
    with_lock do
      runs.open.first || runs.create!(trigger:).tap do |run|
        update!(next_check_at: interval_hours.hours.from_now)
        CheckFeedJob.perform_later(run)
      end
    end
  end

  def pause  = update!(paused: true)

  # A feed that was paused past its time is read soon
  def resume
    update!(paused: false)
    ImportNextArticleJob.perform_later
  end

  # The articles stay in the atlas. Those that wait and that no other feed has are given up.
  def remove
    transaction do
      Article.waiting.where(id: feed_articles.select(:article_id))
             .where.not(id: FeedArticle.where.not(feed_id: id).select(:article_id))
             .find_each { it.feed_articles.delete_all && it.destroy! }
      destroy!
    end
  end

  def interval_name = INTERVALS.key(interval_hours)
  def last_run      = runs.max_by(&:id)
end
