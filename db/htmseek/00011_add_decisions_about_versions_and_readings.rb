# frozen_string_literal: true

# What becomes of the versions before a new one: replaces says that they go when
# it is the current one. And what a person said about a reading that was held.
class AddDecisionsAboutVersionsAndReadings < HTM::Migration
  DECISIONS = %w[gone kept].freeze

  def up
    alter_table(:htmseek_versions) { add_column :replaces, TrueClass, null: false, default: false }
    alter_table(:htmseek_readings) do
      add_column :decision,   String, text: true
      add_column :decided_by, String, text: true
      add_constraint :htmseek_readings_decisions, decision: DECISIONS
    end
  end
end
