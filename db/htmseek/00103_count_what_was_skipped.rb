# frozen_string_literal: true

# How many documents of a reading were not taken because there is nothing to keep, or
# because they are not asked for now. And whether the source listed all it has: without
# that, one that was held misses only what said itself that it is gone. All that were
# held until now were complete. started_at: when its job began it, which may have waited long.
class CountWhatWasSkipped < HTM::Migration
  def up
    alter_table(:htmseek_readings) do
      add_column :skipped,  Integer,   null: false, default: 0
      add_column :complete, TrueClass, null: false, default: true
      add_column :started_at, :timestamptz
    end
  end
end
