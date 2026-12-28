# frozen_string_literal: true

# What the jobs have to say about a collection, by what it is about; and how many
# of the documents that a reading found could not be taken
class AddNotesAndFailedCounts < HTM::Migration
  def up
    alter_table(:htmseek_collections) { add_column :notes, :jsonb, null: false, default: Sequel.lit("'{}'::jsonb") }
    alter_table(:htmseek_readings)    { add_column :failed, Integer, null: false, default: 0 }
  end
end
