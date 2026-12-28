# What is done with one source of a collection
class Sources::BaseController < ApplicationController
  include CollectionScoped

  private
    def source          = @source ||= collection.sources_dataset.first!(id: params[:source_id])
    def go_back(notice) = redirect_back_or_to([ collection, source ], notice:, status: :see_other)
end
