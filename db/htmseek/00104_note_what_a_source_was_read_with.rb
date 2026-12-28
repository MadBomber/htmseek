# frozen_string_literal: true

# The place and the settings that a source was read with, as a digest: by each reading, and by
# the one after which its losses were settled last. When they are others now, what is missing may only be looked for elsewhere
class NoteWhatASourceWasReadWith < HTM::Migration
  def up = %i[htmseek_sources htmseek_readings].each { |table| alter_table(table) { add_column :read_with, String, text: true } }
end
