# One thing, for the drawer
class Api::ThingsController < Api::BaseController
  include LimitedBySetting

  allow_unauthenticated_access
  # A name or a term is a search, which keeps others waiting
  limit_by_setting "visitor_steps", within: 5.minutes, unless: :authenticated?, with: :too_many, name: "things"

  # What the drawer shows one of: the reader answers to these, and is asked for nothing else
  KINDS = %w[article proposition entity tag].freeze

  def show
    kind, id = params.values_at(:kind, :id)
    refuse(404, "There is nothing here.") unless KINDS.include?(kind)
    number   = Integer(id, 10, exception: false) or refuse(404, "There is no #{kind} #{id}.")
    json(find(kind, number) || refuse(404, "There is no #{kind} #{number} in this memory."))
  end

  private
    # The kind is from the route, never from the request, and one of KINDS
    def find(kind, number) = Htmseek::Reader.new(collection).public_send(kind, number)
end
