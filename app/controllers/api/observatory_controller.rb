# The charts, all of the same slice of the articles
class Api::ObservatoryController < Api::BaseController
  include Observed

  allow_unauthenticated_access

  def charts = json(observatory.charts)

  # Apart from the others: the first one after a start works out the map
  def meaning = json(observatory.meaning(Htmseek::Observatory.field(data)))

  # How many articles have each value of a facet that is declared for the collection
  def facet
    key = params[:key]
    refuse 404, "There is no facet #{key} here." unless Htmseek.registry.facets_for(kinds: kinds).any? { it.key == key }

    json(observatory.values(key, limit: integer_param(:limit, Htmseek::Observatory::Tables::ROWS, 1..1000)))
  end

  private
    # Of the sources, as the page has them, and of what is there from others that are gone
    def kinds = collection.kinds | data.kinds
end
