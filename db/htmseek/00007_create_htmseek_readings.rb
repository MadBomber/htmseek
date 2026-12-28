# frozen_string_literal: true

# One reading of a source, and what it came to
class CreateHtmseekReadings < HTM::Migration
  STATES   = %w[queued running finished failed].freeze
  TRIGGERS = %w[schedule manual].freeze
  COUNTS   = %i[found added changed gone left_over].freeze

  def up
    create_table(:htmseek_readings) do
      primary_key :id, type: :Bignum
      foreign_key :source_id, :htmseek_sources, type: :Bignum, null: false, on_delete: :cascade
      String :trigger, text: true, null: false, default: "schedule"
      String :state,   text: true, null: false, default: "queued"
      COUNTS.each { Integer it, null: false, default: 0 }
      TrueClass :held, null: false, default: false
      String :error, text: true
      column :finished_at, :timestamptz
      column :created_at,  :timestamptz, null: false, default: Sequel::CURRENT_TIMESTAMP

      index %i[source_id id], name: :htmseek_readings_source
      constraint :htmseek_readings_states, state: STATES
      constraint :htmseek_readings_triggers, trigger: TRIGGERS
    end
  end
end
