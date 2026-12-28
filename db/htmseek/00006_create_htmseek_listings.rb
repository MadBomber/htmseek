# frozen_string_literal: true

# That a source lists a document, and as it was when it was seen last
class CreateHtmseekListings < HTM::Migration
  def up
    create_table(:htmseek_listings) do
      primary_key :id, type: :Bignum
      foreign_key :source_id,   :htmseek_sources,   type: :Bignum, null: false, on_delete: :cascade
      foreign_key :document_id, :htmseek_documents, type: :Bignum, null: false, on_delete: :cascade
      String :stamp, text: true
      column :last_seen_at, :timestamptz, null: false
      column :gone_at,      :timestamptz
      column :created_at,   :timestamptz, null: false, default: Sequel::CURRENT_TIMESTAMP

      unique %i[source_id document_id]
      index :document_id, name: :htmseek_listings_document
    end
  end
end
