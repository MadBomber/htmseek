# One thing, for the drawer
class Api::ThingsController < Api::BaseController
  include LimitedBySetting

  # The kind is from the route, never from the request. Each is a method of what finds it
  READERS = { "article" => :reader, "proposition" => :reader, "entity" => :reader, "tag" => :reader, "topic" => :topics }.freeze

  allow_unauthenticated_access
  # A name or a term is a search, which keeps others waiting
  limit_by_setting "visitor_steps", within: 5.minutes, unless: :authenticated?, with: :too_many, name: "things"

  def show
    kind, id = params.values_at(:kind, :id)
    number   = Integer(id, 10, exception: false) or refuse(404, "There is no #{kind} #{id}.")
    json(find(kind, number) || refuse(404, "There is no #{kind} #{number} in this memory."))
  end

  private
    def find(kind, number) = send(READERS.fetch(kind)).public_send(kind, number)
    def reader = Htmseek::Reader.new(collection)
    def topics = Htmseek::Reader::Topic.new(data)
end
