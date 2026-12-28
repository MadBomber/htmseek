# frozen_string_literal: true

# What a document leads to, beside its details, where it cannot be looked up by its other end. to_key is the
# key of a document of the same source or kind of sources (key_scope), which need not be there yet.
class CreateHtmseekLinks < HTM::Migration
  def up
    create_table(:htmseek_links) do
      primary_key :id, type: :Bignum
      foreign_key :document_id, :htmseek_documents, type: :Bignum, null: false, on_delete: :cascade
      String :to_key, text: true, null: false
      String :kind,   text: true

      index [ :document_id, :to_key, Sequel.function(:coalesce, :kind, "") ], unique: true, name: :htmseek_links_once
      index :to_key, name: :htmseek_links_to_key
    end
    fill
  end

  # A part of the documents with each statement, as none may take longer than HTM's limit for one
  def fill(size = 5_000)
    documents = db[:htmseek_documents]
    first, last = documents.min(:id), documents.max(:id)
    first&.step(last, size) { |from| db[FILL, from, from + size].insert }
  end

  # In the order of the document. None to itself, and none to a key that is too long for a document's.
  FILL = <<~SQL
    INSERT INTO htmseek_links (document_id, to_key, kind)
    SELECT id, link ->> 'to', nullif(left(link ->> 'kind', 50), '') FROM htmseek_documents,
      jsonb_array_elements(CASE WHEN jsonb_typeof(details -> 'links') = 'array' THEN details -> 'links' END) WITH ORDINALITY AS given (link, place)
    WHERE id >= ? AND id < ? AND link ->> 'to' NOT IN (key, '') AND octet_length(link ->> 'to') <= 2000
    ORDER BY id, place
    ON CONFLICT DO NOTHING
  SQL
end
