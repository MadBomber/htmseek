# Has all work of the models wait, for all collections, and lets it go on
class Jobs::HoldsController < ApplicationController
  include ForAdministrators

  before_action :require_administrator

  def create
    ImportQueue.hold_for(Current.user)
    go_back "The work of the models is held. What is at work is finished first."
  end

  def destroy
    ImportQueue.release
    go_back "The work of the models goes on."
  end

  private
    def go_back(notice) = redirect_back_or_to(jobs_path, notice:, status: :see_other)
end
