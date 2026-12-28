# What a document has beside its text: what its source brought, and what
# enrichers added to that. The two are kept apart (the columns brought, and gave
# of the enrichments), so that either can be another without losing the other.
module Document::Filled
  # @return [Array<Hash>] who made it: { "name" => ..., "places" => [...] }
  def people = details.to_h["people"].to_a

  # @return [Array<Hash>] of vocabularies: { "vocabulary" => ..., "code" => ..., "name" => ... }
  def terms = details.to_h["terms"].to_a

  # @return [Array<Hash>] to other documents, by their keys: { "to" => ..., "kind" => ... }. See Link for those that are there
  def links = details.to_h["links"].to_a

  # @param limit [Integer]
  # @return [Array<Link::End>] the documents it leads to, in its own order
  def links_to(limit: 100) = Link.from(self, limit:)

  # @param limit [Integer]
  # @return [Array<Link::End>] the documents that lead to it, by title
  def linked_from(limit: 100) = Link.to(self, limit:)

  # @return [Hash{Symbol => Integer}] how many there are of both, without a limit
  def link_counts = { links_to: Link.count_from(self), linked_from: Link.count_to(self) }

  # @param given [Htmseek::Document] as its source has it now
  # @return [Boolean] whether anything is another. Of the text only its words count.
  def differs?(given)
    row = Document.plain(given, kind)
    another_text?(given) || row.slice(:address, :date) != values.slice(:address, :date) || row[:own] != own
  end

  # Takes over what its source has now. Within a change of the store.
  #
  # @param given [Htmseek::Document]
  # @param replaces [Boolean] whether the older versions go when a new one is in the memory
  # @return [Boolean] whether its text is another
  def revise(given, replaces:)
    another = another_text?(given)
    own, about = Document.plain(given, kind).then { [ it[:own], it.except(:own) ] }
    fill(own, **about)
    if another
      Version.receive(self, given.text, replaces:)
      self.retry
    end
    another
  end

  # Writes what its source brought together with what enrichers gave
  #
  # @param own [Hash] "facets" and "details", as its source brought them
  # @param more [Hash] other columns
  # @return [self]
  def fill(own = self.own, **more)
    gifts = enrichments_dataset.order(:enricher).select_map(:gave).reject(&:empty?)
    all   = gifts.reduce(own) { |sum, gave| Htmseek::Enriching::Gift.add(sum, gave) }
    update(**more, facets: all["facets"], details: all["details"], brought: (own if gifts.any?))
    Link.note(self)
    self
  end

  # @param text [String] of its current version
  # @return [Htmseek::Stored] as an enricher gets it
  def stored(text)
    people = self.people.map { Htmseek::Person.new(name: it["name"], places: it["places"].to_a) }
    Htmseek::Stored.new(id:, kind:, key:, title:, text:, facets: facets.to_h, people:, details: details.to_h.except(*Htmseek::Enriching::Gift::LISTS))
  end

  # @return [Hash] "facets" and "details" as its source brought them
  def own = JSON.parse(JSON.generate(brought || { "facets" => facets, "details" => details }))

  # Its current text is another than before: what enrichers said of it is asked
  # for again, and versions that were to be replaced go
  #
  # @return [void]
  def another_text!
    Enrichment.where(document_id: id).ask_again
    update(imported_at: nil) # its steps begin anew
    Version.clear_replaced(id)
  end

  private
    # The memory begins with the title, so another title is another text
    def another_text?(given)
      last = versions_dataset.reverse(:number).get(:digest)
      given.title != title || Version.digest(given.text) != last
    end
end
