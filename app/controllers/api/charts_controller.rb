# How the documents that match a query spread: the charts of the Distributions tab
class Api::ChartsController < Api::BaseController
  include Narrowed

  allow_unauthenticated_access

  def index
    unless_known do
      json(Htmseek::Charts.new(result_set, place).to_h)
      no_store if result_set.trouble
    end
  end

  private
    # Shared with the charts, so that all of an answer is about one revision
    def place = @place ||= Htmseek::ResultSet::Place.new(collection, Htmseek.registry)

    def result_set = @result_set ||= Htmseek::ResultSet.new(query, collection, place:)
end
