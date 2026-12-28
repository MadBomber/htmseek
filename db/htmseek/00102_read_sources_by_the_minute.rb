# frozen_string_literal: true

# A source may be read every few minutes. every_hours stays, rounded up, for an
# earlier version that is started again
class ReadSourcesByTheMinute < HTM::Migration
  def up
    alter_table(:htmseek_sources) { add_column :every_minutes, Integer }
    db[:htmseek_sources].update(every_minutes: Sequel[:every_hours] * 60)
    alter_table(:htmseek_sources) do
      set_column_not_null :every_minutes
      add_constraint(:htmseek_sources_every_minutes) { every_minutes > 0 }
    end
  end
end
