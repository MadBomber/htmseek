# frozen_string_literal: true

# What a source listed and brought no document, with the reason, so that it is not asked for at every reading
class CreateHtmseekRefusals < HTM::Migration
  WHAT = %w[skip withdrawn failed gone doubt].freeze

  def up
    create_table(:htmseek_refusals) do
      primary_key :id, type: :Bignum
      foreign_key :source_id, :htmseek_sources, type: :Bignum, null: false, on_delete: :cascade
      String  :key,    text: true, null: false
      String  :stamp,  text: true
      String  :what,   text: true, null: false
      String  :reason, text: true, null: false
      String  :asked_with, text: true # the settings and the version of the plugin then, as a digest
      Integer :tries,  null: false, default: 1
      column :next_try_at, :timestamptz
      column :created_at,  :timestamptz, null: false, default: Sequel::CURRENT_TIMESTAMP
      column :updated_at,  :timestamptz, null: false, default: Sequel::CURRENT_TIMESTAMP

      unique %i[source_id key]
      constraint :htmseek_refusals_what, what: WHAT
    end
  end
end
