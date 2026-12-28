# A document of a collection: on its way into the memory, or in it. Its text is
# kept in versions; which memories hold the current one is in the pieces.
class Document < HtmseekRecord
  include Progress
  include Filled
  include Standing

  many_to_one  :collection
  one_to_many  :versions, order: :number
  one_to_one   :current_version, class: :Version, key: :document_id, conditions: { current: true }
  one_to_many  :listings
  one_to_many  :enrichments
  many_to_many :sources, join_table: :htmseek_listings

  dataset_module do
    def live = where(forgotten_at: nil)

    # Forgotten by a person: no source brings them back
    def kept_away = exclude(forgotten_at: nil).exclude(Sequel.like(:forgotten_by, "source:%"))

    # Forgotten because a source had them no more: back when one lists them again
    def dropped = exclude(forgotten_at: nil).where(Sequel.like(:forgotten_by, "source:%"))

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
      kind  = source.kind
      create(collection_id: source.collection_id, kind:, scope_source_id: scope, key:, **described(given, kind))
        .tap { Version.receive(it, given.text) && Link.note(it) }
    end

    # @param given [Htmseek::Document]
    # @param kind [String] of its source
    # @return [Hash] title:, address: and date: as in its row, and own: its "facets" and "details" as they are read from there
    def plain(given, kind)
      about = described(given, kind)
      own   = JSON.parse(JSON.generate(about.slice(:facets, :details)))
      { **about.except(:facets, :details), own: }
    end

    # A facet that is not of its type is left out, which is noted among the details
    #
    # @param given [Htmseek::Document]
    # @param kind [String] of its source
    # @return [Hash] all of it but the text
    def described(given, kind)
      facets, notes = Htmseek::Described.new.received(kind, given.facets)
      more = { people: given.people, terms: given.terms, links: given.links }.transform_values { |list| list.map(&:to_h) }.merge(facet_notes: notes + Htmseek::FreeTags.notes(given.terms))
      { title: given.title, address: given.address, date: given.date, facets:, details: { **given.details, **more.reject { |_, list| list.empty? } } }
    end
  end

  # @param limit [Integer]
  # @return [Array<Link::End>] the documents it leads to, in its own order
  def links_to(limit: 100) = Link.from(self, limit:)

  # @param limit [Integer]
  # @return [Array<Link::End>] the documents that lead to it, by title
  def linked_from(limit: 100) = Link.to(self, limit:)

  # @return [Integer, nil] the memory that its current text begins with
  def node_id = node_ids.first

  # @return [Integer, nil] what the views know it by, once it is in the memory
  def shown_as = (id if stored? && !forgotten?)

  # @return [Array<Integer>] the memories of its current text, in order
  def node_ids
    Piece.where(version_id: Version.where(document_id: id, current: true).select(:id)).order(:position).select_map(:node_id)
  end

  # @return [Array<Integer>] of the sources that list it now
  def source_ids = listings_dataset.where(gone_at: nil).order(:source_id).select_map(:source_id)

  # @return [Array<Integer>] of the sources that list it or ever did
  def all_source_ids = listings_dataset.order(:source_id).select_map(:source_id)

  # @return [String] where it can be read; "#" for what is no web address: it is whatever the source said
  def web_address = address.to_s.match?(%r{\Ahttps?://}) ? address : "#"

  # @return [Array<String>] what its source said and was left out
  def facet_notes = details.to_h["facet_notes"].to_a

  def validate
    super
    validates_presence %i[kind key title]
  end
end
