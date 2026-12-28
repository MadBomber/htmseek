# What is installed, and what it does. The page comes with step 2.6.
class PluginsController < ApplicationController
  def index = render("shared/to_come", status: :not_implemented, locals: { title: "Plugins" })
end
