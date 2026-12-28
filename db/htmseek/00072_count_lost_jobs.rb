# frozen_string_literal: true

# How often a step was asked for again because its job was lost. That is another matter than a model that
# did not answer, which tries counts.
class CountLostJobs < HTM::Migration
  def up = alter_table(:htmseek_tries) { add_column :lost, Integer, null: false, default: 0 }
end
