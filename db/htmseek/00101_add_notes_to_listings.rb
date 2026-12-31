# frozen_string_literal: true

# What a source wants to be told of a document at its next reading, such as an ETag, and when it was fetched last
class AddNotesToListings < HTM::Migration
  def up
    alter_table(:htmseek_listings) do
      add_column :note,     :jsonb
      add_column :asked_at, :timestamptz
    end
  end
end
