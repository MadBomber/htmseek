# For what is counted in a slice of the articles, as the charts are. All take the
# same filters: from and to (years), topic, type (of an entity).
module Observed
  private
    # @return [Htmseek::Observatory]
    def observatory
      from, to, topic = %i[from to topic].map { Integer(params[it], exception: false) }
      Htmseek::Observatory.new(data, from:, to:, topic:, type: params[:type].presence)
    end
end
