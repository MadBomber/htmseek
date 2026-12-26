# A PubMed article on its way into the memory. PMIDs are unique, so an article
# that several feeds have is imported once.
class Article < ApplicationRecord
  belongs_to :feed_run, optional: true
  has_many :feed_articles, dependent: :delete_all
  has_many :feeds, through: :feed_articles

  enum :state, %w[waiting importing imported failed].index_by(&:itself), default: "waiting"
  validates :pmid, presence: true, uniqueness: true

  # Waits, and not only for paused feeds
  scope :importable, -> { waiting.where(id: FeedArticle.where(feed_id: Feed.active.select(:id)).select(:article_id)) }

  # @param item [PubmedFeed::Article]
  # @return [Article]
  def self.from_feed(item, run: nil)
    create!(pmid: item.pmid, title: item.title, content: item.content, metadata: item.metadata, published_on: item.date, feed_run: run)
  end

  # Takes over the articles a memory has already, so that they are not imported again
  #
  # @param db [Sequel::Database] HTM's
  # @return [Integer] how many were new here
  def self.adopt(db, feed)
    known = pluck(:pmid).to_set
    rows  = db[:nodes].where(deleted_at: nil, namespace: HTM::Namespace.home).where(Sequel.lit("metadata @> ?::jsonb", { source: "pubmed" }.to_json))
                      .select(:id, :content, :metadata, :occurred_at, :created_at).order(:id).all
    transaction do
      rows.each do |row|
        metadata = row[:metadata].to_h.except("enrichment", "robot_review")
        article  = find_or_create_by!(pmid: metadata["pmid"]) do |new|
          new.assign_attributes(title: metadata["title"], content: row[:content], metadata:, published_on: row[:occurred_at],
                                state: "imported", node_id: row[:id], imported_at: row[:created_at])
        end
        feed.feed_articles.find_or_create_by!(article:)
      end
    end
    rows.count { !known.include?(it[:metadata]["pmid"]) }
  end

  # Takes the next one. Two workers never get the same.
  #
  # @return [Article, nil]
  def self.claim
    while (id = importable.order(:id).pick(:id))
      claimed = waiting.where(id:).update_all(state: "importing", started_at: Time.current, error: nil, updated_at: Time.current)
      return find(id) if claimed == 1
    end
  end

  # After a restart: nobody works on these any more
  def self.release_interrupted = importing.update_all(state: "waiting", updated_at: Time.current)

  def imported!(node_id) = update!(state: "imported", node_id:, error: nil, imported_at: Time.current)

  # Tries again later; for what is not the article's fault
  def put_back(message = nil) = update!(state: "waiting", error: message&.truncate(300))
  def fail_with(message)      = update!(state: "failed", error: message.to_s.truncate(300))
  def retry                   = update!(state: "waiting", error: nil, attempts: 0)

  def url = "https://pubmed.ncbi.nlm.nih.gov/#{pmid}/"
end
