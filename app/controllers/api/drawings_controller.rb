# The documents of a query as a graph, or what would narrow them far enough to be one
class Api::DrawingsController < Api::BaseController
  include Narrowed

  allow_unauthenticated_access

  def show
    unless_known do
      json(Htmseek::Drawing.new(result_set).to_h)
      no_store if result_set.trouble
    end
  end
end
