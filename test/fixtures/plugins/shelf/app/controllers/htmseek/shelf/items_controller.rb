# What a plugin's controller may use: the collection in the address, and json
class Htmseek::Shelf::ItemsController < Htmseek::PluginController
  allow_unauthenticated_access only: :index

  def index  = json(collection: collection.slug, namespace: HTM::Namespace.home, memories: HTM::Models::Node.count)
  def create = json(made: true)
end
