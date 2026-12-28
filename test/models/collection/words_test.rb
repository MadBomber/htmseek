require "test_helper"

class CollectionWordsTest < ActiveSupport::TestCase
  test "how a collection is read, and by whom it is seen" do
    assert_equal "Garden", Collection.new(domain: "garden").read_as
    assert_equal "General. The plugin of its domain, waves, is missing", Collection.new(domain: "waves").read_as
    assert_equal [ "Everyone", "Signed in only" ], [ true, false ].map { Collection.new(public: it).seen_by }
  end
end
