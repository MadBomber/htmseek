require "test_helper"

class CollectionsHelperTest < ActionView::TestCase
  test "sources with their kinds, a kind that is gone by its name" do
    summary = ->(sources, kinds) { Collection::Summaries::Summary.new(documents: 0, sources:, kinds:) }
    assert_equal "none", sources_of(summary.call(0, []))
    assert_equal "3 · waves, Shelf", sources_of(summary.call(3, %w[waves shelf]))
  end

  test "how a collection is read, and by whom it is seen" do
    assert_equal "Garden", read_as(Collection.new(domain: "garden"))
    assert_equal "General. The plugin of its domain, waves, is missing", read_as(Collection.new(domain: "waves"))
    assert_equal [ "Everyone", "Signed in only" ], [ true, false ].map { seen_by(Collection.new(public: it)) }
  end
end
