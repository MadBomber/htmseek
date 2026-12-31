# frozen_string_literal: true

# HTM leaves nothing on a memory that says whether its relations were looked for,
# nor how often a step was asked for again after no model had answered. And a
# collection notes that it changed though its revision was not raised yet.
class NoteWhatHtmDoesNot < HTM::Migration
  def up
    create_table(:htmseek_relations) do
      foreign_key :node_id, :nodes, type: :Bignum, primary_key: true, on_delete: :cascade
      Integer :asked, null: false, default: 1 # how many jobs were asked for
      Integer :done,  null: false, default: 0 # the last of them that found what there is
    end
    create_table(:htmseek_tries) do
      foreign_key :node_id, :nodes, type: :Bignum, null: false, on_delete: :cascade
      String :step, text: true, null: false
      Integer :tries, null: false, default: 1
      primary_key %i[node_id step]
    end
    alter_table(:htmseek_collections) do
      add_column :told_at, :timestamptz
      add_column :untold, TrueClass, null: false, default: false
    end
    # Until now the relations were looked for right after the embedding
    db[:htmseek_relations].insert(%i[node_id done], db[:nodes].exclude(embedding: nil).select(:id, 1))
  end
end
