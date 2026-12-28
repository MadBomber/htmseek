require "test_helper"
require "support/narrowing"

# What earlier versions left of documents on memories that were theirs
class LeftoversTest < ActiveSupport::TestCase
  include Narrowing

  setup { fill_shelves }

  def store = Htmseek::Memory::Store.new(@shelf)
  def leftovers = Htmseek::Memory::Leftovers.new(@shelf)
  def links(key) = HTM.db[:node_tags].join(:tags, id: :tag_id).where(node_id: node_of(key))
  def names(key) = links(key).where(Sequel[:node_tags][:deleted_at] => nil).order(:name).select_map(:name)
  def node_of(key) = named(key).then { |book| Piece.where(version_id: book.versions_dataset.select(:id)).get(:node_id) }

  # As it was done before: the link stays, and says when it was taken away
  def lose(key, *names)
    @shelf.within { HTM::Models::NodeTag.link_names(node_id: node_of(key), names:) }
    HTM.db[:node_tags].where(node_id: node_of(key), tag_id: HTM.db[:tags].where(name: names).select(:id)).update(deleted_at: Time.now - 60)
  end

  test "a term that was taken away long ago does not come back with its memory" do
    lose(:ferns, "beds:south")
    assert_equal 1, leftovers.delete_terms
    store.forget(named(:ferns), by: "ann@example.org")
    without_models { store.restore(named(:ferns)) }

    assert_equal %w[beds:north], names(:ferns)
    assert_equal 0, leftovers.delete_terms
  end

  test "of a forgotten memory only what went before it, and only terms" do
    lose(:ferns, "beds:south", "weather:rain")
    store.forget(named(:ferns), by: "ann@example.org")
    HTM.db[:node_tags].insert(node_id: node_of(:mosses), tag_id: HTM.db[:tags].where(name: "weather:rain").get(:id), deleted_at: Time.now)

    assert_equal 1, leftovers.delete_terms
    assert_equal [ "weather:rain" ], links(:ferns).exclude(name: "beds:north").select_map(:name)
    assert_equal [ "weather:rain" ], links(:mosses).exclude(Sequel[:node_tags][:deleted_at] => nil).select_map(:name)
    without_models { store.restore(named(:ferns)) }
    assert_includes names(:ferns), "beds:north"
  end

  test "those of another collection are left alone" do
    lose(:ferns, "beds:south")
    fill_attic
    assert_equal 0, Htmseek::Memory::Leftovers.new(@attic).delete_terms
  end

  test "forgotten memories of documents that are gone are counted" do
    assert_equal 0, leftovers.orphans
    nodes = HTM.db[:nodes].where(id: %i[ferns mint].map { node_of(it) })
    nodes.update(metadata: Sequel.lit("metadata || '{\"document_id\": 99999999}'"))
    assert_equal 0, leftovers.orphans
    nodes.update(deleted_at: Time.now)

    assert_equal 2, leftovers.orphans
  end

  test "all of it is told of each collection" do
    lose(:ferns, "beds:south")
    HTM.db[:nodes].where(id: node_of(:mint)).update(metadata: Sequel.lit("metadata - 'dated'"))

    assert_equal [ "Garden shelf: 1 memories were brought in line with their documents.",
                   "Garden shelf: 1 links to terms that a document had lost were deleted, 0 forgotten memories name a document that was removed." ],
                 Htmseek::Memory::Leftovers.told.grep(/Garden shelf/)
  end
end
