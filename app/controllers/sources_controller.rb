# The places a collection is filled from
class SourcesController < ApplicationController
  include CollectionScoped
  include ForAdministrators

  FIELDS = [ :name, :where, :every_minutes, :limit, { own_settings: {} } ].freeze

  BANDS = 500 # documents that the page of a source draws, the newest

  before_action :require_administrator, except: %i[index show]
  before_action :set_source, only: %i[show edit update destroy]

  def index
    @sources   = collection.sources_dataset.by_name.all
    @idle      = Htmseek::Plugins.idle.values
    @overview  = Source::Overview.new(@sources)
    @report    = Pipeline::Report.new(collection)
    @works     = Htmseek::Enriching.all(collection)
    @latest    = with_states(first_of(collection.documents_dataset.live.stored.reverse(:updated_at), "latest_documents"))
    @forgotten = Htmseek::Reader::Forgotten.new(collection, limit: 3).to_h
  end

  def show
    documents  = @source.listed_documents.live
    @readings  = first_of(@source.readings_dataset, "readings")
    @failures  = Pipeline::Failures.new(collection, documents)
    @failed    = @failures.first(shown("failures"))
    @refused   = first_of(@source.refusals_dataset.doubts_first, "failures")
    @refusals  = @source.refusals_dataset.tally
    @documents = with_states(documents.order(Sequel.desc(:date, nulls: :last), Sequel.desc(:id)).limit(BANDS).all)
    @report    = Pipeline::Report.new(collection)
    @overview  = Source::Overview.new([ @source ])
  end

  def new
    kinds   = Htmseek.registry.sources.map { it.about.kind }
    kind    = params[:kind] || kinds.first
    @source = Source.new(kind:).paced if kinds.include?(kind)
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
      count = shown(what)
      count.zero? ? [] : rows.limit(count).all
    end

    def shown(what) = Htmseek::Settings.get("core", "#{what}_shown")

    # @param documents [Array<Document>]
    # @return [Hash{Document => String}] each with its state, in their order
    def with_states(documents)
      states = Pipeline.new(collection).states(Document.where(id: documents.map(&:id)))
      documents.index_with { states[it.id] }.compact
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
