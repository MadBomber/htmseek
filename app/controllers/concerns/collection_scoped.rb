# For what is about one collection, the one in the address: /c/:collection/...
#
# Everything the request does is done within its namespace. To a visitor a
# private collection is as one that does not exist: it is looked for before
# anything else, so no answer tells the two apart.
module CollectionScoped
  extend ActiveSupport::Concern

  included do
    prepend_around_action :within_collection
    helper_method :collection
  end

  private
    # @return [Collection]
    def collection = @collection ||= Collection.visible(params[:collection], signed_in_user) || no_collection

    def within_collection(&) = collection.within(&)

    def no_collection = raise(ActionController::RoutingError, "No route matches #{request.path.inspect}")
end
