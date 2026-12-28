# The places a collection is filled from
class SourcesController < ApplicationController
  include CollectionScoped
  include ForAdministrators

  FIELDS = [ :name, :where, :every_hours, :limit, { own_settings: {} } ].freeze

  before_action :require_administrator, except: %i[index show]
  before_action :set_source, only: %i[show edit update destroy]

  def index
    @sources = collection.sources_dataset.by_name.all
    @counts  = Listing.states_by_source(@sources)
    @queue   = QueueReport.new(collection)
    @works   = Htmseek::Enriching.all(collection)
    @latest  = first_of(collection.documents_dataset.exclude(state: "waiting").reverse(:updated_at), "latest_documents")
  end

  def show
    documents  = @source.documents_dataset
    @readings  = first_of(@source.readings_dataset, "readings")
    @failed    = first_of(documents.failed.order(:id), "failures")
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
    # @param rows [Sequel::Dataset]
    # @param what [String]
    # @return [Array] as many as the settings want on the page, which may be none
    def first_of(rows, what)
      count = Htmseek::Settings.get("core", "#{what}_shown")
      count.zero? ? [] : rows.limit(count).all
    end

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
