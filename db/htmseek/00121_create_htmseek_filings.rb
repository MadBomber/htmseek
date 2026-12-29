# frozen_string_literal: true

# The tags that a document was given for terms of open vocabularies: path is the tag, names what is written
# at each of its levels below the prefix. The path cannot be worked out again later, as the rule or the prefix
# may be another by then, and from it nobody can read what was written.
class CreateHtmseekFilings < HTM::Migration
  def up
    create_table(:htmseek_filings) do
      foreign_key :document_id,   :htmseek_documents,   type: :Bignum, null: false, on_delete: :cascade
      foreign_key :collection_id, :htmseek_collections, type: :Bignum, null: false, on_delete: :cascade
      column :path,  'text COLLATE "C"', null: false # in the order of its characters, so that what is below a path stands together
      column :names, "text[]", null: false
      primary_key %i[document_id path]
      index %i[collection_id path document_id], name: :htmseek_filings_path
    end
  end
end
