# The documents that a source has to do with
module Source::Contents
  # Those whose keys mean something in this source only (key_scope: :source).
  # Without it nobody could tell which they are, so they go with it.
  #
  # @return [Sequel::Dataset]
  def own_documents = Document.where(scope_source_id: id)

  # @return [Sequel::Dataset] the documents of the collection that its keys can mean
  def candidates
    Document.where(collection_id:, kind:, scope_source_id: (id if plugin.about.key_scope == :source))
  end

  # @return [Sequel::Dataset] those that it lists or ever did
  def listed_documents = Document.where(id: listings_dataset.select(:document_id))

  # @return [Sequel::Dataset] those that wait for their first time in the memory, and that no other source has
  def given_up
    others = Listing.exclude(source_id: id).select(:document_id)
    listed_documents.exclude(id: others).exclude(id: Version.where(current: true).select(:document_id)).where(started_at: nil, failed_at: nil)
  end

  # @return [Reading, nil] the last one that came to an end, if a person has to say what is right
  def held_reading = readings_dataset.finished.first&.then { it if installed? && it.undecided? }
end
