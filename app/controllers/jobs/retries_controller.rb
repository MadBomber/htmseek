# Does again what failed in a collection: one step of a document, or all with a step or an error
class Jobs::RetriesController < ApplicationController
  include OneCollection

  def create
    collection = set_collection or return go_back("There is nothing to do again.")
    return go_back("#{helpers.pluralize(Htmseek::Memory::Answers.new(collection).again, "kept answer")} will be tried again.") if params[:answers]

    only = params.permit(:step, :error, :document).to_h.compact_blank.symbolize_keys
    return head(:bad_request) if only.empty?

    again = Pipeline::Failures.new(collection, collection.documents_dataset).where(**only).retry
    go_back "#{helpers.pluralize(again, "document")} will be tried again."
  end

  private
    def go_back(notice) = redirect_back_or_to(jobs_path, notice:, status: :see_other)
end
