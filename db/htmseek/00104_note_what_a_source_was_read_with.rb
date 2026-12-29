# frozen_string_literal: true

# read_with: the place and the settings that a source was read with, as a digest: by each
# reading, and by the one after which its losses were settled last. When they are others
# now, what is missing may only be looked for elsewhere.
# listed_all_at: when it said last that it lists all it has; one that was read before is taken to do so.
# failures: how often in a row it could not be read
class NoteWhatASourceWasReadWith < HTM::Migration
  def up
    alter_table(:htmseek_readings) { add_column :read_with, String, text: true }
    alter_table(:htmseek_sources) do
      add_column :read_with, String, text: true
      add_column :listed_all_at, :timestamptz
      add_column :failures, Integer, null: false, default: 0
    end
    db[:htmseek_sources].update(listed_all_at: :last_read_at)
  end
end
