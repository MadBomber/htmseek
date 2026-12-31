# Any address under /api that is nothing
class Api::MissingController < Api::BaseController
  allow_unauthenticated_access

  def show = render_error(404, "There is nothing here.")
end
