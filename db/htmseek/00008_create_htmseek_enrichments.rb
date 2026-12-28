# frozen_string_literal: true

# What an enricher has done for a document, or has still to do
class CreateHtmseekEnrichments < HTM::Migration
  STATES = %w[waiting done failed].freeze

  def up
    create_table(:htmseek_enrichments) do
      primary_key :id, type: :Bignum
      foreign_key :document_id, :htmseek_documents, type: :Bignum, null: false, on_delete: :cascade
      String  :enricher, text: true, null: false
      String  :state,    text: true, null: false, default: "waiting"
      Integer :attempts, null: false, default: 0
      String  :error,    text: true
      column :next_at,    :timestamptz
      column :done_at,    :timestamptz
      column :created_at, :timestamptz, null: false, default: Sequel::CURRENT_TIMESTAMP
      column :updated_at, :timestamptz, null: false, default: Sequel::CURRENT_TIMESTAMP

      unique %i[document_id enricher]
      index %i[enricher state next_at], name: :htmseek_enrichments_waiting
      constraint :htmseek_enrichments_states, state: STATES
    end
  end
end
