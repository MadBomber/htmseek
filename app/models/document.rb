# A document of a collection: on its way into the memory, or in it. Its text is
# kept in versions; which memories hold the current one is in the pieces.
class Document < HtmseekRecord
  many_to_one  :collection
  one_to_many  :versions, order: :number
  one_to_one   :current_version, class: :Version, key: :document_id, conditions: { current: true }
  one_to_many  :listings
  one_to_many  :enrichments
  many_to_many :sources, join_table: :htmseek_listings

  states :waiting, :importing, :imported, :failed

  dataset_module do
    def live = where(forgotten_at: nil)

    # Waits, and not only for paused sources
    def importable = waiting.live.where(id: Listing.where(source_id: Source.active.select(:id)).select(:document_id))
  end

  class << self
    # A document that a source brought, to be imported
    #
    # @param source [Source]
    # @param key [String]
    # @param given [Htmseek::Document]
    # @return [Document]
    def receive(source, key, given)
      scope = source.id if source.plugin.about.key_scope == :source
      create(collection_id: source.collection_id, kind: source.kind, scope_source_id: scope, key:, **described(given))
        .tap { Version.receive(it, given.text) }
    end

    # @param given [Htmseek::Document]
    # @return [Hash] all of it but the text
    def described(given)
      facets = given.facets.transform_values { Htmseek::Facet.stored(it) }
      more   = { people: given.people, terms: given.terms, links: given.links }.transform_values { |list| list.map(&:to_h) }
      { title: given.title, address: given.address, date: given.date, facets:, details: { **given.details, **more.reject { |_, list| list.empty? } } }
    end

    # Takes the next one. Two workers never get the same.
    #
    # @return [Document, nil]
    def claim
      while (id = importable.order(:id).get(:id))
        now     = Time.current
        claimed = waiting.where(id:).update(state: "importing", started_at: now, error: nil, updated_at: now)
        return self[id] if claimed == 1
      end
    end

    # After a restart: nobody works on these any more
    #
    # @return [Integer] how many
    def release_interrupted = importing.update(state: "waiting", updated_at: Time.current)
  end

  # Puts it into the memory, which takes about a minute
  #
  # @raise [StandardError] see DocumentImport#call
  def import
    update(attempts: attempts + 1)
    DocumentImport.new(self).call
    imported!
  end

  # Waits again when another try may do it, but not for ever
  #
  # @param problem [ImportProblem]
  # @param tries [Integer]
  def not_imported(problem, tries:)
    attempts < tries && problem.passing? ? put_back(problem.message) : fail_with(problem.short)
  end

  def imported! = update(state: "imported", error: nil, imported_at: Time.current)

  # Tries again later; for what is not the document's fault
  def put_back(message = nil) = update(state: "waiting", error: message&.truncate(300))
  def fail_with(message)      = update(state: "failed", error: self.class.short(message))
  def retry                   = update(state: "waiting", error: nil, attempts: 0)

  def forgotten? = !forgotten_at.nil?

  # @return [Integer, nil] the memory that its current text begins with
  def node_id = node_ids.first

  # @return [Array<Integer>] the memories of its current text, in order
  def node_ids
    Piece.where(version_id: Version.where(document_id: id, current: true).select(:id)).order(:position).select_map(:node_id)
  end

  # @return [Array<Integer>] of the sources that have it
  def source_ids = listings_dataset.where(gone_at: nil).order(:source_id).select_map(:source_id)

  # @return [Array<Hash>] who made it: { "name" => ..., "places" => [...] }
  def people = details.to_h["people"].to_a

  def validate
    super
    validates_presence %i[kind key title]
  end
end
