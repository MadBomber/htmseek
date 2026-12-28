# frozen_string_literal: true

# When a job was run last
class IndexRunsByJob < HTM::Migration
  def up = alter_table(:htmseek_runs) { add_index %i[job finished_at], name: :htmseek_runs_job }
end
