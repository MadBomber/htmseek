# The documents of a query as a graph: as many of them as the reader chose (documents= and shared= in the address)
class Api::DrawingsController < Api::BaseController
  include Narrowed
  include Sized

  allow_unauthenticated_access

  def show
    unless_known(*size.to_h.values) do
      json(Htmseek::Drawing.new(result_set, size:).to_h)
      no_store if result_set.trouble
    end
  end
end
