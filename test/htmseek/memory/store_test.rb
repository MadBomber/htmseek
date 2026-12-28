require "test_helper"

# Documents that go into the memory of a collection, and out of it. The numbers
# of the documents here are never those of their memories.
class StoreTest < ActiveSupport::TestCase
  setup { @one = remember_document(1, title: "Sleep", text: "They slept.", facets: { "journal" => "Cell" }, date: "2026-01-02") }

  def store = Htmseek::Memory::Store.new(@collection)
  def nodes(collection = @collection) = HTM.db[:nodes].where(namespace: collection.namespace, deleted_at: nil).order(:id)
  def revise(document, text) = without_models { store.store(document, Version.receive(document, text)) }

  test "a document is a memory of its collection, which says whose it is" do
    node = nodes.first

    refute_equal @one.id, @one.node_id
    assert_equal [ @one.node_id, "Sleep\n\nThey slept.", Date.new(2026, 1, 2) ], [ node[:id], node[:content], node[:occurred_at].to_date ]
    assert_equal({ "document_id" => @one.id, "piece" => 0, "kind" => "pubmed", "source_ids" => [ @source.id ], "journal" => "Cell" },
                 node[:metadata].to_h.slice("document_id", "piece", "kind", "source_ids", "journal"))
  end

  test "storing it again changes no memory" do
    was = nodes.all

    assert_equal [ @one.node_id ], without_models { store.store(@one, @one.versions.last) }
    assert_equal was, nodes.all
  end

  test "a new text takes the place of the old one, whose memory is forgotten and whose version stays" do
    old = @one.node_id
    new = revise(@one, "They slept well.").sole

    assert_equal [ [ new ], [ new ] ], [ @one.node_ids, nodes.select_map(:id) ]
    assert_not_nil HTM.db[:nodes].where(id: old).get(:deleted_at)
    assert_equal [ [ "They slept.", false ], [ "They slept well.", true ] ], @one.versions_dataset.order(:number).select_map(%i[text current])
  end

  test "back to an old text is back to its memory" do
    old = @one.node_id
    revise(@one, "They slept well.")

    assert_equal [ old ], revise(@one, "They slept.")
    assert_equal [ old ], nodes.select_map(:id)
  end

  test "a long text is cut into pieces, the first of which begins with the title" do
    text = Array.new(400) { "Paragraph #{it} of the long text." }.join("\n\n")
    ids  = revise(@one, text)

    assert_operator ids.size, :>, 1
    assert_equal ids, @one.node_ids
    assert HTM.db[:nodes].where(id: ids.first).get(:content).start_with?("Sleep")
    assert_equal (0...ids.size).to_a, nodes.all.sort_by { ids.index(it[:id]) }.map { it[:metadata]["piece"] }
  end

  test "when it breaks off, the old text is still the current one, and a second try goes on" do
    old  = @one.node_id
    more = Version.receive(@one, Array.new(400) { "Paragraph #{it} of the long text." }.join("\n\n"))
    seen = 0
    make = Piece.method(:create)
    Piece.stub(:create, ->(**row) { (seen += 1) == 2 ? raise("the power went") : make.call(**row) }) do
      assert_raises(RuntimeError) { without_models { store.store(@one, more) } }
    end
    assert_equal [ [ old ], 1 ], [ @one.node_ids, more.pieces_dataset.count ]

    without_models { store.store(@one, more) }
    assert_equal more.pieces_dataset.count, @one.node_ids.size
  end

  test "a forgotten document leaves the memory, and a restored one is there again" do
    id = @one.node_id
    store.forget(@one, by: "ann@example.com")

    assert_empty nodes.all
    assert_equal [ true, "ann@example.com", 1 ], [ @one.refresh.forgotten?, @one.forgotten_by, @one.versions.size ]
    store.restore(@one)
    assert_equal [ id ], nodes.select_map(:id)
    assert_equal [ false, nil ], [ @one.refresh.forgotten?, @one.forgotten_by ]
  end

  test "a memory that two documents share stays as long as one of them needs it" do
    twin = remember_document(2, source: @source, title: "Sleep", text: "They slept.")
    assert_equal @one.node_id, twin.node_id

    store.forget(@one, by: "ann@example.com")
    assert_equal [ twin.node_id ], nodes.select_map(:id)
    store.forget(twin, by: "ann@example.com")
    assert_empty nodes.all
    store.restore(@one)
    assert_equal [ twin.node_id ], nodes.select_map(:id)
  end

  test "the same document in two collections is two memories, and to forget one leaves the other" do
    other = make_collection
    twin  = remember_document(1, source: make_source(collection: other), title: "Sleep", text: "They slept.")

    refute_equal @one.node_id, twin.node_id
    store.forget(@one, by: "ann@example.com")
    assert_equal [ [], [ twin.node_id ] ], [ nodes, nodes(other) ].map { it.select_map(:id) }
  end

  test "each change raises the revision, so that whoever keeps what they read reads again" do
    was = @collection.refresh.revision
    store.forget(@one, by: "ann@example.com")
    store.restore(@one)
    revise(@one, "New.")

    assert_equal was + 3, @collection.refresh.revision
  end
end
