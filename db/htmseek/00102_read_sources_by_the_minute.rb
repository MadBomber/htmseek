# frozen_string_literal: true

# A source may be read every few minutes. every_hours stays, rounded up, for an
# earlier version that is started again. The default is for that one too: it adds a source without them
class ReadSourcesByTheMinute < HTM::Migration
  def up
    alter_table(:htmseek_sources) { add_column :every_minutes, Integer }
    db[:htmseek_sources].update(every_minutes: Sequel[:every_hours] * 60)
    alter_table(:htmseek_sources) do
      set_column_not_null :every_minutes
      set_column_default :every_minutes, 24 * 60
      add_constraint(:htmseek_sources_every_minutes) { every_minutes > 0 }
    end
  end
end
