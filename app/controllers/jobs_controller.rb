# What is being done in the background. The page comes with step 5.1.
class JobsController < ApplicationController
  def index = render("shared/to_come", status: :not_implemented, locals: { title: "Jobs" })
end
