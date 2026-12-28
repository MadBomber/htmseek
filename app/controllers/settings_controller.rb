# The settings of the application and its plugins. The pages come with step 2.6.
class SettingsController < ApplicationController
  def index = render("shared/to_come", status: :not_implemented, locals: { title: "Settings" })
  def show = index
  def update = head(:not_implemented)
  def destroy = head(:not_implemented)
end
