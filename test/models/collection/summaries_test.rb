require "test_helper"
require "support/shelves"

class CollectionSummariesTest < ActiveSupport::TestCase
  include Shelves

  test "the sources in words, a kind that is gone by its name" do
    said = ->(sources, kinds) { Collection::Summaries::Summary.new(documents: 0, sources:, kinds:).sources_in_words }
    assert_equal "none", said.call(0, [])
    assert_equal "3 · waves, Shelf", said.call(3, %w[waves shelf])
  end

  test "documents that are not forgotten, sources and their kinds, for each" do
    one, other = make_collection, make_collection
    @source = attach_shelf(collection: one)
    attach_shelf(collection: one, where: "attic")
    gone = attach_shelf(collection: one, where: "cellar")
    HTM.db[:htmseek_sources].where(id: gone.id).update(kind: "waves")
    put(ferns: "Shade.", hostas: "Slugs.")
    read
    book("hostas").update(forgotten_at: Time.current, forgotten_by: "ann@example.org")
    summaries = Collection::Summaries.new([ one, other ])

    assert_equal [ 1, 3, %w[shelf waves] ], summaries.of(one).to_h.values
    assert_equal [ 0, 0, [] ], summaries.of(other).to_h.values
  end
end
