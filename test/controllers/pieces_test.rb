require "test_helper"

# A long document is several memories, and is counted and cited as one document
class PiecesTest < ActionDispatch::IntegrationTest
  setup do
    @place   = make_collection("Garden", domain: "garden")
    source   = Source.create(collection_id: @place.id, kind: "shelf", name: "Shelf", where: "main", every_hours: 24)
    document = remember_document("one", collection: @place, source:, kind: "shelf", title: "Notes", text: "Slugs eat hostas.")
    @first   = document.node_id
    @second  = piece(HTM.db[:htmseek_versions].where(document_id: document.id, current: true).get(:id), "Hostas like shade.")
  end

  teardown { Htmseek::Dataset.shelves.clear }

  def piece(version_id, text)
    HTM.db[:nodes].insert(namespace: @place.namespace, content: text, content_hash: SecureRandom.hex(32), epistemic_status: "asserted").tap do |node_id|
      HTM.db[:htmseek_pieces].insert(version_id:, node_id:, position: 1)
    end
  end

  test "health counts the document, which has what one of its pieces has" do
    entity = HTM.db[:entities].insert(namespace: @place.namespace, name: "shade", entity_type: "soil")
    HTM.db[:node_entities].insert(node_id: @second, entity_id: entity, surface_text: "shade")
    rows = @place.within { Htmseek::Health::Coverage.read(HTM.db) }.to_h { [ it[:id], it[:articles] ] }
    assert_equal({ have: 1, of: 1 }, rows["entities"])
    assert_equal 1, rows["embedding"][:of]
  end

  test "the life of the memory has one text for it" do
    lanes = @place.within { Htmseek::Health::Life.timeline("notes") }[:lanes]
    assert_equal 1, lanes.find { it[:kind].to_s == "article" }[:total]
  end

  test "what the crew finds in two pieces is one source with both passages" do
    data  = @place.within { Htmseek::Dataset.read(@place.namespace) }
    found = @place.within { Htmseek::Crew::Library.new(Htmseek::Crew::Reach.whole(data), kept: nil).search_words("hostas") }
    assert_equal [ [ "Hostas like shade.", "Notes\n\nSlugs eat hostas." ] ], found.map { it.passages.sort }
  end
end
