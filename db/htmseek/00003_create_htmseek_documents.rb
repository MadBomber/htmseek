# frozen_string_literal: true

# A document of a collection. key is its name in its source; when the source
# says that its keys are its own (key_scope: :source), scope_source_id is the source.
class CreateHtmseekDocuments < HTM::Migration
  STATES = %w[waiting importing imported failed].freeze

  def up
    create_table(:htmseek_documents) do
      primary_key :id, type: :Bignum
      foreign_key :collection_id,   :htmseek_collections, type: :Bignum, null: false, on_delete: :cascade
      foreign_key :scope_source_id, :htmseek_sources,     type: :Bignum, on_delete: :cascade
      String :kind,    text: true, null: false
      String :key,     text: true, null: false
      String :title,   text: true, null: false
      String :address, text: true
      Date   :date
      column :facets,  :jsonb, null: false, default: Sequel.lit("'{}'::jsonb")
      column :details, :jsonb, null: false, default: Sequel.lit("'{}'::jsonb")
      String  :state,    text: true, null: false, default: "waiting"
      Integer :attempts, null: false, default: 0
      String  :error,    text: true
      column :retry_at,     :timestamptz
      column :started_at,   :timestamptz
      column :imported_at,  :timestamptz
      column :forgotten_at, :timestamptz
      String :forgotten_by, text: true
      column :created_at,   :timestamptz, null: false, default: Sequel::CURRENT_TIMESTAMP
      column :updated_at,   :timestamptz, null: false, default: Sequel::CURRENT_TIMESTAMP

      index [ :collection_id, :kind, Sequel.function(:coalesce, :scope_source_id, 0), :key ], unique: true, name: :htmseek_documents_key
      index :facets, type: :gin, name: :htmseek_documents_facets
      index %i[collection_id state], name: :htmseek_documents_state
      index :scope_source_id, name: :htmseek_documents_scope
      constraint :htmseek_documents_states, state: STATES
    end
  end
end
