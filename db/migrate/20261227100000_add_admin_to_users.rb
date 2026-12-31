# Who may change the settings. Until now all accounts could do the same, so the
# ones that are there stay administrators.
class AddAdminToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :admin, :boolean, null: false, default: true
  end
end
