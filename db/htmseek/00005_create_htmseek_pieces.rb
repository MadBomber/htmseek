# frozen_string_literal: true

# Which memory holds which part of a version. HTM keeps equal texts of a
# namespace as one memory, so one may be a piece of several documents.
class CreateHtmseekPieces < HTM::Migration
  def up
    create_table(:htmseek_pieces) do
      primary_key :id, type: :Bignum
      foreign_key :version_id, :htmseek_versions, type: :Bignum, null: false, on_delete: :cascade
      foreign_key :node_id,    :nodes,            type: :Bignum, null: false, on_delete: :cascade
      Integer :position, null: false
      column :created_at, :timestamptz, null: false, default: Sequel::CURRENT_TIMESTAMP

      unique %i[version_id position]
      index :node_id, name: :htmseek_pieces_node
    end
  end
end
