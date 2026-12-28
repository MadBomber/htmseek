# A shelf (test/fixtures/plugins/shelf) attached to a collection. Its readings and
# imports are done at once, and without models.
module Shelves
  extend ActiveSupport::Concern

  included { setup { Htmseek::Shelf.reset! } }

  # @param own_settings [Hash] such as when_changed: "replace"
  # @return [Source]
  def attach_shelf(collection: @collection ||= make_collection, where: "main", **own_settings)
    Source.create(collection_id: collection.id, kind: "shelf", name: "Shelf #{where}", where:, every_hours: 24, limit: 50, own_settings:)
  end

  # Puts books on the shelf, or changes them
  def put(**texts) = texts.each { |key, text| books[key.to_s] = { title: key.to_s.capitalize, text: } }

  def books = Htmseek::Shelf.items

  # @return [Reading] what reading the source came to; what waits is in the memory afterwards
  def read(source = @source)
    reading = source.add_reading({})
    reading.take(source.reader.list)
    import(source)
    reading.refresh
  end

  # Remembers what waits
  def import(source = @source)
    store = Htmseek::Memory::Store.new(source.collection)
    source.documents_dataset.live.waiting.all.each do |document|
      without_models { store.store(document, document.versions_dataset.reverse(:number).first) }
      finish_steps(document)
    end
  end

  def book(key, source = @source) = Document.first(collection_id: source.collection_id, kind: source.kind, key:)

  # @return [Array<String>] the texts that the memory gives for a book now
  def remembered(key, source = @source)
    ids = Piece.where(version_id: book(key, source).versions_dataset.select(:id)).select(:node_id)
    source.collection.within { HTM::Models::Node.where(id: ids).order(:id).select_map(:content) }
  end

  # @return [Hash] what the memory says beside a book
  def beside(key, source = @source) = source.collection.within { HTM::Models::Node[book(key, source).node_id].metadata.to_h }
end
