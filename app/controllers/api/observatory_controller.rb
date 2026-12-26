# The charts. All take the same filters: from and to (years), topic, type (of an entity).
class Api::ObservatoryController < Api::BaseController
  allow_unauthenticated_access

  def charts = json(observatory.charts)

  # Apart from the others: the first one after a start works out the map
  def meaning = json(observatory.meaning(Atlas::Observatory.field(data)))

  private
    def observatory
      from, to, topic = %i[from to topic].map { Integer(params[it], exception: false) if params[it] }
      Atlas::Observatory.new(data, from:, to:, topic:, type: params[:type].presence)
    end
end
