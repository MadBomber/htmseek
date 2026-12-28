# frozen_string_literal: true

# What was run in the background, a row for each time. Solid Queue forgets when a job began, takes one that
# is tried again for finished, and clears what is finished after a day.
class CreateHtmseekRuns < HTM::Migration
  OUTCOMES = %w[done again failed].freeze

  def up
    create_table(:htmseek_runs) do
      primary_key :id, type: :Bignum
      foreign_key :collection_id, :htmseek_collections, type: :Bignum, on_delete: :cascade
      String :job,     text: true, null: false
      String :step,    text: true
      column :about,   :jsonb, null: false, default: Sequel.lit("'{}'::jsonb")
      String :outcome, text: true, null: false
      String :error,   text: true
      String :message, text: true
      Float  :seconds, null: false
      column :finished_at, :timestamptz, null: false, default: Sequel::CURRENT_TIMESTAMP

      index :finished_at, name: :htmseek_runs_finished
      index %i[step finished_at], name: :htmseek_runs_step
      index :collection_id, name: :htmseek_runs_collection
      constraint :htmseek_runs_outcomes, outcome: OUTCOMES
    end
  end
end
