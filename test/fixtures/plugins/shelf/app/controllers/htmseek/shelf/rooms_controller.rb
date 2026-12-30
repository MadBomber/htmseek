# What a plugin's controller asks about a search: only what Htmseek::PluginController names
class Htmseek::Shelf::RoomsController < Htmseek::PluginController
  allow_unauthenticated_access

  # Beside the query: with=hall, how many are left in that room; in=1-2-3, which of these documents match
  def index
    answer(params[:with], params[:in]) do
      { rooms: search.count("room").values, complete: search.complete?, titles: search.keep(:titles) { titles },
        left: params[:with]&.then { search.total_with("room", it) }, inside: params[:in]&.then { search.among(it.split("-").map(&:to_i)).sort } }.compact
    end
  end

  # What a plugin may not do, and what the tests show to be counted all the same: the core's own ways to the documents
  def direct = json(total: result_set.total)

  def known = unless_known { json(known: false) }

  # Under whose name it keeps
  def whose = json(kept: search.keep(:whose) { params[:as] }, of_all: search.documents.keep(:whose) { params[:as] })

  private
    def titles = search.documents.cards(search.ids).map(&:title)
end
