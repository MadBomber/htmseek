# The places a collection is filled from
class SourcesController < ApplicationController
  include CollectionScoped

  FIELDS = %i[name where every_hours limit when_changed when_deleted].freeze

  before_action :set_source, only: %i[show edit update destroy]

  def index
    @sources = collection.sources_dataset.by_name.all
    @counts  = Listing.states_by_source(@sources)
    @queue   = QueueReport.new(collection)
    @works   = Htmseek::Enriching.all(collection)
    @latest  = collection.documents_dataset.exclude(state: "waiting").reverse(:updated_at).limit(6).all
  end

  def show
    documents  = @source.documents_dataset
    @readings  = @source.readings_dataset.limit(15).all
    @failed    = documents.failed.order(:id).limit(50).all
    @documents = documents.reverse(:date, :id).all
    @queue     = QueueReport.new(collection)
  end

  def new
    kinds   = Htmseek.registry.sources.map { it.about.kind }
    kind    = params[:kind] || kinds.first
    @source = Source.new(kind:, every_hours: 24) if kinds.include?(kind)
  end

  def edit = nil

  def create
    @source = Source.new(collection_id: collection.id, **params.expect(source: [ :kind, *FIELDS ]).to_h.symbolize_keys)
    save("#{@source.name} was added and is being read.", :new) { @source.check(trigger: "manual") }
  end

  def update
    @source.set(params.expect(source: FIELDS).to_h)
    save("Saved.", :edit)
  end

  def destroy
    own = @source.own_documents.count
    @source.remove
    redirect_to collection_sources_path(collection), status: :see_other,
                notice: "#{@source.name} was removed#{own.zero? ? ". Its documents stay in the collection." : ", and its #{helpers.pluralize(own, "document")} with it."}"
  end

  private
    def set_source = @source = collection.sources_dataset.first!(id: params[:id])

    # @param form [Symbol] the page that is shown again when something is wrong
    # @yield when it was saved
    def save(notice, form)
      return render(form, status: :unprocessable_content) unless @source.valid?

      @source.save
      yield if block_given?
      redirect_to [ collection, @source ], notice:
    end
end
