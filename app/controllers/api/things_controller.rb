# One thing, for the drawer
class Api::ThingsController < Api::BaseController
  KINDS = %w[article proposition entity tag topic].freeze # each is a method of Htmseek::Reader

  allow_unauthenticated_access

  def show
    kind, id = params.values_at(:kind, :id) # the kind is from the route, never from the request
    number   = Integer(id, 10, exception: false) or refuse(404, "There is no #{kind} #{id}.")
    json(find(kind, number) || refuse(404, "There is no #{kind} #{number} in this memory."))
  end

  private
    def find(kind, number) = (Htmseek::Reader.new(data).public_send(kind, number) if KINDS.include?(kind))
end
