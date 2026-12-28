# The collections one can open, and a new one
class CollectionsController < ApplicationController
  allow_unauthenticated_access only: %i[index home feeds]

  def index = @collections = Collection.open_to(signed_in_user).by_name.all
  def new   = @collection = Collection.new(domain: Htmseek::Core::GENERAL.name)

  def create
    @collection = Collection.new(collection_params.to_h)
    if @collection.valid?
      @collection.save
      redirect_to collection_sources_path(@collection), notice: "#{@collection.name} is there. Now give it a source."
    else
      render :new, status: :unprocessable_content
    end
  end

  # The address of the application itself
  def home = redirect_to(usual ? collection_path(usual) : collections_path)

  # Where bookmarks from before there were collections lead
  def feeds = redirect_to(usual ? collection_sources_path(usual) : collections_path)

  private
    # @return [Collection, nil] the one visited last, else the first one
    def usual
      @usual ||= Collection.visible(session[:collection], signed_in_user) || Collection.open_to(signed_in_user).by_name.first
    end

    def collection_params = params.expect(collection: %i[name domain public])
end
