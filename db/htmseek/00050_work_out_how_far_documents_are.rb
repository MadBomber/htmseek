# frozen_string_literal: true

# How far a document is, is worked out: from its versions whether its text is in
# the memory, and from what HTM left on the memories which steps are done. Only
# what cannot be seen there is written down: that somebody is storing it now
# (started_at), that storing it failed (failed_at, with error and attempts), and
# that its last step was done and told (imported_at).
class WorkOutHowFarDocumentsAre < HTM::Migration
  def up
    alter_table(:htmseek_documents) { add_column :failed_at, :timestamptz }
    documents = db[:htmseek_documents]
    documents.where(state: "failed").update(failed_at: :updated_at)
    documents.exclude(state: "imported").update(imported_at: nil)
    documents.update(started_at: nil)
    alter_table(:htmseek_documents) do
      drop_constraint :htmseek_documents_states
      drop_index %i[collection_id state], name: :htmseek_documents_state
      drop_column :state
      drop_column :retry_at
      add_index :collection_id, where: { imported_at: nil }, name: :htmseek_documents_under_way
    end
    alter_table(:htmseek_versions) { add_index %i[document_id number], where: { current: false }, name: :htmseek_versions_not_current }
  end
end
