# frozen_string_literal: true

# The settings that somebody changed. updated_by is an email, as the accounts are in another database.
class CreateHtmseekSettings < HTM::Migration
  def up
    create_table(:htmseek_settings) do
      primary_key :id, type: :Bignum
      String :section,    text: true, null: false
      String :key,        text: true, null: false
      column :value,      :jsonb, null: false
      String :updated_by, text: true, null: false
      column :created_at, :timestamptz, null: false, default: Sequel::CURRENT_TIMESTAMP
      column :updated_at, :timestamptz, null: false, default: Sequel::CURRENT_TIMESTAMP

      unique %i[section key]
    end
  end
end
