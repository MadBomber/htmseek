require "test_helper"
require "support/shelves"

class SourceOverviewTest < ActiveSupport::TestCase
  include Shelves

  setup do
    @collection = make_collection
    @one, @other = attach_shelf(where: "main"), attach_shelf(where: "attic")
  end

  test "the last reading of each, and whether one goes on" do
    @one.add_reading({}).fail_with("no")
    last = @one.add_reading({})
    overview = Source::Overview.new([ @one, @other ])

    assert_equal last.id, overview.last_reading(@one).id
    assert_nil overview.last_reading(@other)
    assert_equal [ true, false ], [ @one, @other ].map { overview.going_on?(it) }
  end

  test "a held reading is the last one that is finished, while nobody has decided" do
    @source = @one
    put(ferns: "Shade.", hostas: "Slugs.")
    read
    books.clear
    held = read

    assert_equal held.id, Source::Overview.new([ @one ]).held_reading(@one).id
    held.dismiss(by: "ann@example.org")
    assert_nil Source::Overview.new([ @one ]).held_reading(@one)
    assert_nil Source::Overview.new([ @one ]).held_reading(@other)
  end

  test "the policies of each, its own before those of its kind" do
    mine = attach_shelf(where: "cellar", when_deleted: "forget")
    overview = Source::Overview.new([ @one, mine ])

    assert_equal [ "keep", "forget" ], [ @one, mine ].map { overview.policy(it, "when_deleted") }
  end
end
