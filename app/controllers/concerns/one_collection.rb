# For a page that is the same for all collections, and shows something of one of them: that in the address as
# ?collection=, else the one visited last, else the first
module OneCollection
  extend ActiveSupport::Concern

  private
    # The rail and the switch know it from then on
    #
    # @return [Collection, nil] nil when there is none yet
    def set_collection
      wanted = params[:collection].presence
      return @collection = visible(wanted) || raise(ActionController::RoutingError, "There is no collection #{wanted.inspect}") if wanted

      @collection = visible(session[:collection]) || Collection.open_to(signed_in_user).by_name.first
    end

    def visible(slug) = Collection.visible(slug.to_s, signed_in_user)
end
