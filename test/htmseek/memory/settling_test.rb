require "test_helper"
require "support/narrowing"
require "support/whole_lists"

# Memories from before it was written down whose they are, when that was, and where it is from
class SettlingTest < ActiveSupport::TestCase
  include Narrowing
  include WholeLists

  setup { fill_shelves }

  def nodes = HTM.db[:nodes].where(namespace: @shelf.namespace)
  def settle = Htmseek::Memory::Settling.new(@shelf).call
  def said = nodes.order(:id).select_map(%i[id metadata occurred_at])

  test "nothing is done when all is in line, and nothing is told" do
    assert_no_changes(-> { [ said, @shelf.refresh.values ] }) { assert_equal 0, settle }
  end

  test "what older memories lack is written, once" do
    before = said
    nodes.update(metadata: Sequel.lit("metadata - '{dated,source_ids}'::text[]"))
    assert_equal [ 0, [] ], total_and_listed(@shelf, "y=2001")

    assert_equal BOOKS.size, settle
    assert_equal before, said
    assert_equal 0, settle
    assert_whole_lists(@shelf, "", "y=2001", "f=facet.source.#{@main.id}", "f=facet.source.#{@other.id}")
    assert_equal [ 9, 4 ], [ @main, @other ].map { total_and_listed(@shelf, "f=facet.source.#{it.id}").first }
  end

  test "what a document does not have is written on older memories, by one statement for many" do
    before = said
    nodes.update(metadata: Sequel.lit("metadata - 'lacks'"))
    assert_equal [ 0, [] ], total_and_listed(@shelf, "f=facet.lacks.date")

    assert_equal BOOKS.size, settle
    assert_equal before, said
    assert_equal %w[authors date keywords room sticker year], beside("notes", @other)["lacks"]
    assert_equal %w[sticker], beside("ferns", @main)["lacks"]
    assert_equal [ 1, ids(:notes) ], total_and_listed(@shelf, "f=facet.lacks.date")
    assert_equal 0, settle
  end

  test "the date is the core's to miss, also where the plugin is not installed" do
    Document.where(id: named(:mint).id).update(date: nil)
    lacks = %i[mint ferns].map { named(it).node_id }.then { |ids| -> { ids.map { |id| nodes.where(id:).get(:metadata)["lacks"].include?("date") } } }
    Document.where(collection_id: @shelf.id).update(kind: "gone_plugin")
    settle
    assert_equal [ true, false ], lacks.call
    assert_equal 0, settle
  end

  test "what says a document that is gone, or not its own, is put right, and HTM's own keys stay" do
    ferns, mint, leeks = %i[ferns mint leeks].map { named(it) }
    nodes.where(id: ferns.node_id).update(metadata: Sequel.lit("metadata || ?::jsonb", { document_id: 999_999, enrichment: { done: 1 } }.to_json))
    nodes.where(id: mint.node_id).update(metadata: Sequel.lit("metadata - 'document_id'"))
    Document.where(id: leeks.id).update(forgotten_at: Time.now)

    assert_equal 3, settle
    assert_equal [ ferns.id, { "done" => 1 }, "hall" ], beside("ferns", @main).values_at("document_id", "enrichment", "room")
    assert_equal mint.id, beside("mint", @main)["document_id"]
    assert_not_includes nodes.where(id: leeks.node_id).get(:metadata), "document_id"
    assert_whole_lists(@shelf, "", "y=1998", "f=facet.room.cellar")
  end

  test "a date that is gone, another piece and another kind are put right" do
    Document.where(id: named(:mint).id).update(date: nil)
    nodes.where(id: named(:ivies).node_id).update(metadata: Sequel.lit("metadata || '{\"piece\": 7, \"kind\": \"cupboard\"}'"))

    assert_equal 2, settle
    assert_not_includes beside("mint", @main), "dated"
    assert_equal [ 0, "shelf" ], beside("ivies", @main).values_at("piece", "kind")
    assert_equal 0, settle
  end

  test "a memory that has another date than its document gets that one" do
    Document.where(id: named(:mint).id).update(date: Date.new(1971, 3, 1))
    nodes.where(id: named(:ivies).node_id).update(metadata: Sequel.lit("metadata - 'dated'"), occurred_at: Time.new(1950, 1, 1))
    nodes.where(id: named(:thyme).node_id).update(occurred_until: Time.new(2020, 1, 1))

    assert_equal 3, settle
    assert_equal [ Date.new(1971, 3, 1).to_time, nil ], nodes.where(id: named(:mint).node_id).get(%i[occurred_at occurred_until])
    assert_equal [ ids(:mint), ids(:ivies, :ferns, :leeks).sort, [], [] ], %w[y=1971 y=1998 y=1950 y=2020].map { total_and_listed(@shelf, it).last.sort }
    assert_equal 0, settle
  end

  test "HTM's lock is let go after some memories each" do
    held = []
    nodes.update(metadata: Sequel.lit("metadata - 'source_ids'"))
    nodes.where(id: named(:mint).node_id).update(metadata: Sequel.lit("metadata - 'document_id'"))
    lock = HTM::NodeMerge.method(:lock)
    HTM::NodeMerge.stub(:lock, -> { held << 1 and lock.call }) do
      assert_equal BOOKS.size, Htmseek::Memory::Settling.new(@shelf, few: 2, many: 5).call
    end

    assert_equal 4, held.size # 11 at 5 each, and the one that has to be given to its book
    assert_equal 0, settle
  end
end
