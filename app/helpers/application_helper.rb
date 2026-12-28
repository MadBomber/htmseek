# What every page may use
module ApplicationHelper
  # @return [Collection, nil] the one the page is about; nil on the pages that are the same for all
  def open_collection = (@collection if @collection&.id)

  # @return [Array<Collection>] those that the switch in the bar offers
  def collections_to_open = Collection.open_to(Current.user).by_name.all

  # What the page's scripts have to know of the collection, see Htmseek::Manifest
  def manifest_tag(collection)
    tag.script(raw(json_escape(JSON.generate(Htmseek::Manifest.new(collection).to_h))), type: "application/json", id: "htmseek")
  end
end
