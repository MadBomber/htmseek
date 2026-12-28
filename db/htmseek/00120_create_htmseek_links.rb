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
    db.run(FILL)
  end

  # In the order of the document. None to itself, and none to a key that is too long for a document's.
  FILL = <<~SQL
    INSERT INTO htmseek_links (document_id, to_key, kind)
    SELECT id, link ->> 'to', nullif(link ->> 'kind', '') FROM htmseek_documents, jsonb_array_elements(details -> 'links') WITH ORDINALITY given (link, place)
    WHERE jsonb_typeof(details -> 'links') = 'array' AND link ->> 'to' NOT IN (key, '') AND octet_length(link ->> 'to') <= 2000
    ORDER BY id, place
    ON CONFLICT DO NOTHING
  SQL
end
