class CreateFeedsAndArticles < ActiveRecord::Migration[8.1]
  def change
    create_table :feeds do |t|
      t.string   :name, null: false
      t.string   :url, null: false
      t.string   :token, null: false, index: { unique: true } # the search's own part of the URL
      t.integer  :interval_hours, null: false, default: 24
      t.integer  :article_limit, null: false, default: 50
      t.boolean  :paused, null: false, default: false
      t.datetime :next_check_at, index: true
      t.timestamps
    end

    # One reading of a feed
    create_table :feed_runs do |t|
      t.references :feed, null: false, foreign_key: true
      t.string   :state, null: false, default: "queued"
      t.string   :trigger, null: false, default: "schedule"
      t.integer  :found, null: false, default: 0   # articles in the feed
      t.integer  :present, null: false, default: 0 # already known, so skipped
      t.integer  :added, null: false, default: 0   # put in the queue
      t.integer  :left_over, null: false, default: 0 # above the feed's limit
      t.string   :error
      t.datetime :started_at
      t.datetime :finished_at
      t.timestamps
    end

    # What is known of each article before and after it is in the memory
    create_table :articles do |t|
      t.string   :pmid, null: false, index: { unique: true }
      t.string   :title, null: false
      t.text     :content, null: false
      t.json     :metadata, null: false, default: {}
      t.date     :published_on
      t.string   :state, null: false, default: "waiting", index: true
      t.integer  :attempts, null: false, default: 0
      t.string   :error
      t.bigint   :node_id # in HTM's database
      t.references :feed_run, foreign_key: { on_delete: :nullify }
      t.datetime :started_at
      t.datetime :imported_at
      t.timestamps
    end

    # An article may be in several feeds
    create_table :feed_articles do |t|
      t.references :feed, null: false, foreign_key: true
      t.references :article, null: false, foreign_key: true
      t.datetime :created_at, null: false
      t.index %i[feed_id article_id], unique: true
    end

    # One row: how the import is doing, for the other process and the dashboard
    create_table :import_queues do |t|
      t.integer  :revision, null: false, default: 0
      t.string   :trouble
      t.datetime :retry_at
      t.datetime :mesh_checked_at
      t.string   :mesh_note
      t.timestamps
    end
  end
end
