# The collections one can open, a new one, and the name and the readers of one.
# Making and changing them is for administrators.
class CollectionsController < ApplicationController
  include ForAdministrators

  allow_unauthenticated_access only: %i[index home feeds]
  before_action :require_administrator, only: %i[new create edit update]
  before_action :set_collection, only: %i[edit update]

  def index
    @collections = Collection.open_to(signed_in_user).by_name.all
    @summaries   = Collection::Summaries.new(@collections)
    @form        = blank if signed_in_user&.admin?
  end

  def new = @form = blank

  def create
    @form = Collection.new(params.expect(collection: %i[name domain public]).to_h)
    return render(:new, status: :unprocessable_content) unless @form.valid?

    @form.save
    redirect_to collection_sources_path(@form), notice: "#{@form.name} is there. Now give it a source."
  end

  def edit = nil

  # Its address, its memory and its domain stay. To open it to visitors takes a
  # second yes, which is asked for with the page.
  def update
    @form.set(params.expect(collection: %i[name public]).to_h)
    return render(:edit, status: :unprocessable_content) unless @form.valid?
    return ask_to_open if opening? && params[:confirmed].blank?

    # only what was changed: the revision is the import's to raise
    @form.save_changes
    redirect_to collections_path, status: :see_other, notice: "#{@form.name} was saved."
  end

  # The address of the application itself
  def home = redirect_to(usual.then { it ? collection_path(it) : collections_path })

  # Where bookmarks from before there were collections lead
  def feeds = redirect_to(usual.then { it ? collection_sources_path(it) : collections_path })

  private
    def blank = Collection.new(domain: Htmseek::Core::GENERAL.name, public: false)

    # @collection is the one the page is about, as the header shows it; @form takes what the form gives
    def set_collection
      @collection, @form = Array.new(2) { found }
    end

    # @return [Collection]
    def found
      Collection.visible(params[:slug], signed_in_user) || raise(ActionController::RoutingError, "No route matches #{request.path.inspect}")
    end

    def opening? = @form.public? && !@form.initial_value(:public)

    def ask_to_open
      render :confirm, status: :unprocessable_content, locals: { documents: @collection.documents_dataset.live.count }
    end

    # @return [Collection, nil] the one visited last, else the only one. Of several nobody can say which
    def usual
      Collection.visible(session[:collection], signed_in_user) || Collection.open_to(signed_in_user).limit(2).all.then { |first, *others| first if others.empty? }
    end
end
