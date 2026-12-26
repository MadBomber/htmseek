# One thing, for the drawer
class Api::ThingsController < Api::BaseController
  allow_unauthenticated_access

  def show
    kind   = params[:kind] # from the route, never from the request
    number = Integer(params[:id], 10, exception: false) or refuse(404, "There is no #{kind} #{params[:id]}.")
    json(find(kind, number) || refuse(404, "There is no #{kind} #{number} in this memory."))
  end

  private
    def find(kind, number)
      reader = Atlas::Reader.new(data)
      case kind
      when "article"     then reader.article(number)
      when "proposition" then reader.proposition(number)
      when "entity"      then reader.entity(number)
      when "tag"         then reader.tag(number)
      when "topic"       then reader.topic(number)
      end
    end
end
