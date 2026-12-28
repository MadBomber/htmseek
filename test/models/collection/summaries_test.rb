require "test_helper"

class CollectionSummariesTest < ActiveSupport::TestCase
  test "the sources in words, a kind that is gone by its name" do
    said = ->(sources, kinds) { Collection::Summaries::Summary.new(documents: 0, sources:, kinds:).sources_in_words }
    assert_equal "none", said.call(0, [])
    assert_equal "3 · waves, Shelf", said.call(3, %w[waves shelf])
  end

  test "documents that are not forgotten, sources and their kinds, for each" do
    one, other = make_collection, make_collection
    source = make_source("a", collection: one)
    make_source("b", collection: one)
    Source.create(collection_id: one.id, kind: "shelf", name: "Shelf", where: "main", every_hours: 24)
    make_document(1, source:)
    make_document(2, source:).update(forgotten_at: Time.current, forgotten_by: "ann@example.org")
    summaries = Collection::Summaries.new([ one, other ])

    assert_equal [ 1, 3, %w[pubmed shelf] ], summaries.of(one).to_h.values
    assert_equal [ 0, 0, [] ], summaries.of(other).to_h.values
  end
end
