class AddHeldByToImportQueues < ActiveRecord::Migration[8.1]
  def change = add_column(:import_queues, :held_by, :string)
end
