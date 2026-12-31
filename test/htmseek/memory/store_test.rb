require "test_helper"

# Documents that go into the memory of a collection, and out of it. The numbers
# of the documents here are never those of their memories.
class StoreTest < ActiveSupport::TestCase
  setup { @one = remember_document(1, title: "Sleep", text: "They slept.", facets: { "room" => "Hall" }, date: "2026-01-02") }

  def store = Htmseek::Memory::Store.new(@collection)
  def nodes(collection = @collection) = HTM.db[:nodes].where(namespace: collection.namespace, deleted_at: nil).order(:id)
  def revise(document, text) = without_models { store.store(document, Version.receive(document, text)) }

  test "a document is a memory of its collection, which says whose it is" do
    node = nodes.first

    refute_equal @one.id, @one.node_id
    assert_equal [ @one.node_id, "Sleep\n\nThey slept.", Date.new(2026, 1, 2) ], [ node[:id], node[:content], node[:occurred_at].to_date ]
    assert_equal({ "document_id" => @one.id, "piece" => 0, "kind" => "catalogue", "source_ids" => [ @source.id ], "room" => "Hall" },
                 node[:metadata].to_h.slice("document_id", "piece", "kind", "source_ids", "room"))
  end

  test "a memory says whether its document has a date, and follows when that is another" do
    said = -> { [ nodes.first[:metadata]["dated"], nodes.first[:occurred_at].to_date ] }
    assert_equal [ true, Date.new(2026, 1, 2) ], said.call

    @collection.within { Htmseek::Memory::Annotation.new(@one).call { @one.update(date: "1998-04-01") } }
    assert_equal [ true, Date.new(1998, 4, 1) ], said.call

    @collection.within { Htmseek::Memory::Annotation.new(@one).call { @one.update(date: nil) } }
    assert_nil nodes.first[:metadata]["dated"]
    assert_nil remember_document(2).then { HTM.db[:nodes].first(id: it.node_id)[:metadata]["dated"] }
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

  test "nobody waits to forget a document while others read, store or ask a model" do
    robots = [ Htmseek::Memory::READER, "PubMed Reader" ]
    busy, enough = Queue.new, Queue.new
    others = robots.map { |robot| Thread.new { Htmseek::Memory.with(robot, namespace: @collection.namespace) { busy << robot && enough.pop } } }
    robots.size.times { busy.pop }

    Timeout.timeout(10) { store.forget(@one, by: "ann@example.org") }
    assert_empty nodes.all
  ensure
    others.each { enough << true }
    others.each(&:join)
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
    make = Piece.method(:note)
    Piece.stub(:note, ->(**how) { (seen += 1) == 2 ? raise("the power went") : make.call(**how) }) do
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

  # @return [Array<Symbol>] the steps that count as failed
  def failed_steps = @collection.within { HTM::StepFailures.list.map(&:step) }.sort

  def fail_step(step) = @collection.within { HTM::EnrichmentStamp.clear(@one.node_id, step) && HTM::StepFailures.record([ @one.node_id ], step, HTM::NotFoundError.new("gone")) }

  test "what failed while a document was forgotten waits once it is restored, what failed before stays failed" do
    fail_step(:tags)
    travel(1.minute) do
      store.forget(@one, by: "ann@example.com")
      Time.stub(:now, 2.minutes.from_now.to_time) { fail_step(:entities) }
      without_models { store.restore(@one) }
    end

    assert_equal [ %i[tags], [ @one.node_id ] ], [ failed_steps, @collection.within { Htmseek::Memory::Steps.missing([ @one.node_id ]) }[:entities] ]
  end

  test "relations that were being looked for while a document was forgotten and restored are looked for again" do
    Htmseek::Memory::Relations.asked(@one.node_id)
    Htmseek::Memory::Relations.doing(@one.node_id) do
      store.forget(@one, by: "ann@example.com")
      without_models { store.restore(@one) }
    end
    assert_equal "waiting", state_of(@one)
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
    changes = [ -> { store.forget(@one, by: "ann@example.com") }, -> { store.restore(@one) }, -> { revise(@one, "New.") } ]
    changes.each.with_index(1) do |change, minutes|
      travel(minutes.minutes) { assert_difference("@collection.refresh.revision", 1, &change) }
    end
  end

  # ── what happens while the models are at work, which is after the memory was made and before its version is the current one ──

  # Stores a document, and does the block when its first piece is in the memory
  def store_while(document, version = document.versions.last, &meanwhile)
    note = Piece.method(:note)
    once = ->(**piece) { note.call(**piece).tap { meanwhile&.then { |act| meanwhile = nil; act.call } } }
    Piece.stub(:note, once) { without_models { store.store(document, version) } }
    assert_nil meanwhile, "nothing happened meanwhile"
  end

  test "a document that is forgotten while it is imported stays forgotten, and can be restored" do
    two = make_document(2, source: @source, title: "Dreams", text: "They dreamt.")
    store_while(two) { store.forget(Document[two.id], by: "ann@example.com") }

    assert_equal [ "Sleep\n\nThey slept." ], nodes.select_map(:content)
    assert_predicate two.refresh, :forgotten?
    without_models { store.restore(two) }
    assert_equal [ @one.node_id, two.node_id ], nodes.select_map(:id)
  end

  test "what comes into the memory after its document was forgotten is forgotten too, when the import breaks off" do
    two  = make_document(2, source: @source, text: Array.new(400) { "Paragraph #{it} of the long text." }.join("\n\n"))
    note = Piece.method(:note)
    seen = 0
    acts = { 2 => -> { store.forget(Document[two.id], by: "ann@example.com") }, 3 => -> { raise "the power went" } }
    Piece.stub(:note, ->(**piece) { acts[seen += 1]&.call; note.call(**piece) }) do
      assert_raises(RuntimeError) { without_models { store.store(two, two.versions.last) } }
    end

    assert_equal 2, two.versions.last.pieces_dataset.count
    assert_equal [ @one.node_id ], nodes.where(id: Piece.select(:node_id)).select_map(:id)
  end

  test "after a crash, what a forgotten document left in the memory is forgotten" do
    two = make_document(2, source: @source, text: "They dreamt.", now: :storing)
    without_models { store.send(:remember, Htmseek::Memory::Draft.new(two, two.versions.last)) }
    two.update(forgotten_at: Time.current, forgotten_by: "ann@example.com")
    Document.release_interrupted

    assert_equal [ @one.node_id ], nodes.select_map(:id)
    assert_equal [ true, "ann@example.com", nil ], two.refresh.then { [ it.forgotten?, it.forgotten_by, it.started_at ] }
  end

  test "a memory that a document shares with one that is being imported stays when that document is forgotten" do
    twin = make_document(2, source: @source, title: "Sleep", text: "They slept.", now: :storing)
    here = nil
    store_while(twin) do
      store.forget(Document[@one.id], by: "ann@example.com")
      here = nodes.count
    end

    assert_equal 1, here
    assert_equal [ twin.refresh.node_id ], nodes.select_map(:id)
  end

  test "a memory that another document gave up during the import is there when the version becomes the current one" do
    twin = make_document(2, source: @source, title: "Sleep", text: "They slept.")
    store_while(twin) { store.store(Document[@one.id], Version.receive(@one, "They slept well.")) }

    assert_equal [ @one.refresh.node_id, twin.refresh.node_id ].sort, nodes.select_map(:id)
  end

  test "an older version that is stored again is there, and the later one is forgotten" do
    first = @one.versions.first
    old   = @one.node_id
    revise(@one, "They slept well.")

    assert_equal [ old ], without_models { store.store(@one, first) }
    assert_equal [ [ old ], [ old ], true ], [ @one.node_ids, nodes.select_map(:id), first.refresh.current? ]
  end

  test "an older version whose memory a caretaker has replaced gets a new one" do
    old = @one.node_id
    new = revise(@one, "They slept well.").sole
    HTM::Models::NodeLink.link(from: new, to: old, kind: "supersedes")
    now = without_models { store.store(@one, @one.versions.first) }.sole

    refute_includes [ old, new ], now
    assert_equal [ [ now ], [ now ] ], [ @one.node_ids, nodes.select_map(:id) ]
  end

  test "a document whose text was stored again meanwhile is restored to the memory that has it now" do
    old = @one.node_id
    store.forget(@one, by: "ann@example.com")
    now = HTM.db[:nodes].insert(HTM.db[:nodes].where(id: old).select_hash(:id, %i[content content_hash namespace]).values.first.then { %i[content content_hash namespace].zip(it).to_h })
    without_models { store.restore(@one) }

    assert_equal [ [ now ], [ now ], false ], [ @one.node_ids, nodes.select_map(:id), @one.refresh.forgotten? ]
  end

  test "documents that are discarded leave no memory, but for what another document has" do
    twin  = remember_document(2, source: @source, title: "Sleep", text: "They slept.")
    three = remember_document(3, source: @source, text: "Theirs only.")
    store.discard(Document.where(id: [ @one.id, three.id ]))

    assert_equal [ [ twin.id ], [ twin.node_id ] ], [ @collection.documents_dataset.select_map(:id), nodes.select_map(:id) ]
  end

  test "a document that is removed while it is imported leaves nothing in the memory" do
    two = make_document(2, source: @source, text: Array.new(400) { "Paragraph #{it} of the long text." }.join("\n\n"))
    assert_raises(Sequel::ForeignKeyConstraintViolation) { store_while(two) { store.discard(Document.where(id: two.id)) } }

    assert_equal [ @one.node_id ], nodes.select_map(:id)
  end
end
