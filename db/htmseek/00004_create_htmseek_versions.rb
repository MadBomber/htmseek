# frozen_string_literal: true

# The text of a document as it was read at a time. The current one is what the memory holds.
class CreateHtmseekVersions < HTM::Migration
  def up
    create_table(:htmseek_versions) do
      primary_key :id, type: :Bignum
      foreign_key :document_id, :htmseek_documents, type: :Bignum, null: false, on_delete: :cascade
      Integer   :number,  null: false
      String    :digest,  text: true, null: false
      String    :text,    text: true, null: false
      TrueClass :current, null: false, default: false
      column :fetched_at, :timestamptz, null: false
      column :created_at, :timestamptz, null: false, default: Sequel::CURRENT_TIMESTAMP

      unique %i[document_id number]
      index :document_id, unique: true, where: { current: true }, name: :htmseek_versions_current
    end
  end
end
