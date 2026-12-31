# frozen_string_literal: true

# A collection: documents that are read, searched and drawn together. It lives
# in a namespace of HTM, and what HTMseek writes down about it in another.
class CreateHtmseekCollections < HTM::Migration
  def up
    create_table(:htmseek_collections) do
      primary_key :id, type: :Bignum
      String :name,              text: true, null: false
      String :slug,              text: true, null: false, unique: true
      String :namespace,         text: true, null: false, unique: true
      String :answers_namespace, text: true, null: false, unique: true
      String :domain,            text: true, null: false
      TrueClass :public,         null: false, default: false
      column :revision,   :bigint, null: false, default: 0
      column :created_at, :timestamptz, null: false, default: Sequel::CURRENT_TIMESTAMP
      column :updated_at, :timestamptz, null: false, default: Sequel::CURRENT_TIMESTAMP

      index Sequel.function(:lower, :name), unique: true, name: :htmseek_collections_name
    end
  end
end
