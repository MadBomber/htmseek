# The enrichers that run in a collection
class EnrichersController < ApplicationController
  include CollectionScoped
  include ForAdministrators

  # it is work for every document of the collection
  before_action :require_administrator

  # Asks one about every document again
  def update
    work = Htmseek::Enriching.find(collection, params[:id])
    return head(:not_found) unless work

    count = work.restart
    FindEnrichingJob.perform_later
    redirect_to collection_sources_path(collection), status: :see_other, notice: "#{work.about.title}: #{helpers.pluralize(count, "document")} will be asked about again."
  end
end
