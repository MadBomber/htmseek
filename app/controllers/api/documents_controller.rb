# A document as it is stored: what was read of it at which time, and taking it out of the memory.
# What it says is in Api::ThingsController.
class Api::DocumentsController < Api::BaseController
  allow_unauthenticated_access only: %i[history version unfound]

  # The page asks for it with every article, so it says too whether forgetting is offered
  def history = json(**history_of(live).to_h, forget: !signed_in_user.nil? && offered?)
  def version = json(history_of(live).version(number(:number)) || refuse(404, "There is no such version."))

  # A page of what was taken out, the last one first
  def forgotten = json(Htmseek::Reader::Forgotten.new(collection, page: integer_param(:page, 1, 1..100_000)).to_h)

  # Those of a source that no search finds, for the page of results
  def unfound = json(Htmseek::Reader::Unfound.new(collection, number(:source)).to_h || refuse(404, "There is no such source here."))

  def forget
    refuse 403, "Forgetting a document is not offered here. See the settings." unless offered?

    changed(live) { |document| store.forget(document, by: signed_in_user.email_address) }
  end

  def restore = changed(find(documents.exclude(forgotten_at: nil))) { store.restore(it) }

  private
    def offered?         = Htmseek::Settings.get("core", "offer_forget")
    def store            = Htmseek::Memory::Store.new(collection)
    def history_of(document) = Htmseek::Reader::History.new(document)
    def documents        = Document.where(collection_id: collection.id)
    def live             = find(documents.live)
    def find(among)      = among.first(id: number(:id)) || refuse(404, "There is no such document here.")
    def number(name)     = Integer(params[name], 10, exception: false).to_i

    # It is seen at once: no view and no search answers from before the change
    def changed(document)
      yield document
      collection.changed_now!
      Htmseek::Dataset.shelves.forget(collection)
      Htmseek::Memory.forget_recalls
      json(id: document.id, title: document.title, forgotten: document.forgotten?)
    end
end
