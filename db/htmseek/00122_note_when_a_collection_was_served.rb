# frozen_string_literal: true

# served_at: when a document of the collection was taken to be stored last, so that the next is of the one
# that waits longest. The runs of a collection are read the newest first, for the time a piece took lately.
class NoteWhenACollectionWasServed < HTM::Migration
  def up
    alter_table(:htmseek_collections) { add_column :served_at, :timestamptz }
    alter_table(:htmseek_runs) { add_index %i[collection_id finished_at], name: :htmseek_runs_collection_time }
  end
end
