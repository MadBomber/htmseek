# Articles by who wrote them, or where the authors work
class Api::AuthorsController < Api::BaseController
  LONGEST = 200

  allow_unauthenticated_access

  # ?q=crnic, and &name=... to choose one of the authors found
  def index
    query, name = params.values_at(:q, :name)
    refuse 400, "Type a name or an institution." unless query.is_a?(String) && query.present?
    refuse 400, "That is too long for a name. Shorten it to #{LONGEST} characters." if query.size > LONGEST

    json(data.authors.answer(query.strip, name: (name if name.is_a?(String) && name.present?)))
  end
end
