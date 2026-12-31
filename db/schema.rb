# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_28_090000) do
  create_table "articles", force: :cascade do |t|
    t.string "pmid", null: false
    t.string "title", null: false
    t.text "content", null: false
    t.json "metadata", default: {}, null: false
    t.date "published_on"
    t.string "state", default: "waiting", null: false
    t.integer "attempts", default: 0, null: false
    t.string "error"
    t.bigint "node_id"
    t.integer "feed_run_id"
    t.datetime "started_at"
    t.datetime "imported_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["feed_run_id"], name: "index_articles_on_feed_run_id"
    t.index ["pmid"], name: "index_articles_on_pmid", unique: true
    t.index ["state"], name: "index_articles_on_state"
  end

  create_table "feed_articles", force: :cascade do |t|
    t.integer "feed_id", null: false
    t.integer "article_id", null: false
    t.datetime "created_at", null: false
    t.index ["article_id"], name: "index_feed_articles_on_article_id"
    t.index ["feed_id", "article_id"], name: "index_feed_articles_on_feed_id_and_article_id", unique: true
    t.index ["feed_id"], name: "index_feed_articles_on_feed_id"
  end

  create_table "feed_runs", force: :cascade do |t|
    t.integer "feed_id", null: false
    t.string "state", default: "queued", null: false
    t.string "trigger", default: "schedule", null: false
    t.integer "found", default: 0, null: false
    t.integer "present", default: 0, null: false
    t.integer "added", default: 0, null: false
    t.integer "left_over", default: 0, null: false
    t.string "error"
    t.datetime "started_at"
    t.datetime "finished_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["feed_id"], name: "index_feed_runs_on_feed_id"
  end

  create_table "feeds", force: :cascade do |t|
    t.string "name", null: false
    t.string "url", null: false
    t.string "token", null: false
    t.integer "interval_hours", default: 24, null: false
    t.integer "article_limit", default: 50, null: false
    t.boolean "paused", default: false, null: false
    t.datetime "next_check_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["next_check_at"], name: "index_feeds_on_next_check_at"
    t.index ["token"], name: "index_feeds_on_token", unique: true
  end

  create_table "import_queues", force: :cascade do |t|
    t.integer "revision", default: 0, null: false
    t.string "trouble"
    t.datetime "retry_at"
    t.datetime "mesh_checked_at"
    t.string "mesh_note"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "held_by"
  end

  create_table "sessions", force: :cascade do |t|
    t.integer "user_id", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id"], name: "index_sessions_on_user_id"
  end

  create_table "users", force: :cascade do |t|
    t.boolean "admin", default: true, null: false
    t.string "email_address", null: false
    t.string "password_digest", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["email_address"], name: "index_users_on_email_address", unique: true
  end

  add_foreign_key "articles", "feed_runs", on_delete: :nullify
  add_foreign_key "feed_articles", "articles"
  add_foreign_key "feed_articles", "feeds"
  add_foreign_key "feed_runs", "feeds"
  add_foreign_key "sessions", "users"
end
