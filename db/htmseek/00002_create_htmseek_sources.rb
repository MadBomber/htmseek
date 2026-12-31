# frozen_string_literal: true

# A place that is read for documents: a saved search, a site, a folder
class CreateHtmseekSources < HTM::Migration
  def up
    create_table(:htmseek_sources) do
      primary_key :id, type: :Bignum
      foreign_key :collection_id, :htmseek_collections, type: :Bignum, null: false, on_delete: :cascade
      String  :kind,        text: true, null: false
      String  :name,        text: true, null: false
      String  :where,       text: true, null: false
      Integer :every_hours, null: false
      column  :overrides,   :jsonb, null: false, default: Sequel.lit("'{}'::jsonb")
      TrueClass :paused,    null: false, default: false
      column :next_read_at, :timestamptz
      column :last_read_at, :timestamptz
      column :created_at,   :timestamptz, null: false, default: Sequel::CURRENT_TIMESTAMP
      column :updated_at,   :timestamptz, null: false, default: Sequel::CURRENT_TIMESTAMP

      unique %i[collection_id name]
      index :next_read_at, where: { paused: false }, name: :htmseek_sources_due
      constraint(:htmseek_sources_every_hours) { every_hours > 0 }
    end
  end
end
