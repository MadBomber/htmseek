# frozen_string_literal: true

# HTM takes the moment a memory was stored for its time when nobody said another.
# Counted by years, a document without a date would be one of this year. So the
# memories of those that have one say so: see Memory::Draft#metadata.
class NoteWhichDocumentsHaveADate < HTM::Migration
  def up
    run <<~SQL
      UPDATE nodes SET metadata = nodes.metadata || '{"dated": true}'::jsonb FROM htmseek_documents documents
      WHERE nodes.metadata -> 'document_id' = to_jsonb(documents.id) AND documents.date IS NOT NULL
    SQL
  end
end
