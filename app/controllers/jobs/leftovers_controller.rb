# A failed job that is no step of a document
class Jobs::LeftoversController < ApplicationController
  include ForAdministrators

  before_action :require_administrator, only: :destroy

  def update
    LeftoverJobs.again(failed)
    go_back "The job will be run again."
  end

  def destroy
    failed.discard
    go_back "The job was discarded."
  end

  private
    # Somebody else may have been quicker
    def failed = LeftoverJobs.all.find(params[:id])

    def go_back(notice) = redirect_back_or_to(jobs_list_path(state: "failed"), notice:, status: :see_other)
end
