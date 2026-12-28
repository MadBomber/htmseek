require "test_helper"

class SourceTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  test "the same search is one source of a collection, whatever follows it" do
    make_source("abc")
    again = { kind: "pubmed", name: "again", every_hours: 24, where: "https://pubmed.ncbi.nlm.nih.gov/rss/search/abc/?limit=5&fc=9" }

    assert_equal [ "Where belongs to a source that is already here" ], Source.new(collection_id: @collection.id, **again).tap(&:valid?).errors.full_messages
    assert_predicate Source.new(collection_id: make_collection.id, **again), :valid?
  end

  test "what is no place for its kind, and a kind without a plugin, are refused" do
    one = Source.new(collection_id: make_collection.id, kind: "pubmed", name: "x", every_hours: 24, where: "https://evil.example/")
    assert_match(/\AWhere must be a PubMed search feed/, one.tap(&:valid?).errors.full_messages.sole)

    one.kind = "waves"
    assert_equal [ "Kind is not installed" ], one.tap(&:valid?).errors.full_messages
  end

  test "its own settings take the place of those of its kind" do
    assert_equal 50, make_source("a").limit
    assert_equal 7, make_source("b", limit: "7").refresh.limit
    assert_equal [ "Limit must be 200 or less" ], Source.first.tap { it.limit = 201 }.tap(&:valid?).errors.full_messages
  end

  test "a check is not begun twice, and plans the next" do
    source = make_source(every_hours: 6)
    freeze_time do
      reading = nil
      assert_enqueued_jobs(1, only: ReadSourceJob) { reading = source.check }
      assert_no_enqueued_jobs(only: ReadSourceJob) { assert_equal reading, source.check }
      assert_equal 6.hours.from_now, source.next_read_at
    end
  end

  test "due are the sources whose time has come and that are not paused" do
    due = make_source("a", next_read_at: 1.minute.ago)
    make_source("b", next_read_at: 1.minute.ago, paused: true)
    make_source("c", next_read_at: 1.minute.from_now)

    assert_equal [ due.id ], Source.due.select_map(:id)
  end

  test "a removed source leaves its documents, but not those that only it was waiting for" do
    one, two = make_source("a"), make_source("b")
    done, _mine, shared = make_document(1, source: one, now: :stored), make_document(2, source: one), make_document(3, source: one)
    Listing.note(two.id, { shared.id => nil })
    one.remove

    assert_equal [ done.id, shared.id ], @collection.documents_dataset.order(:id).select_map(:id)
  end

  test "a document that is in the memory already stays when it waits again for a new text" do
    source   = make_source
    document = remember_document(1, source:)
    Version.receive(document, "Another text.")
    source.remove

    assert_equal [ document.id ], @collection.documents_dataset.select_map(:id)
  end

  test "documents whose keys are the source's own go with it, and so do their memories, but for what others have" do
    shelves = %w[main attic].map { |where| Source.create(collection_id: make_shelves.id, kind: "shelf", name: where, where:, every_hours: 24) }
    ferns, twin, moss = [ [ 0, "ferns", "Shade." ], [ 1, "ferns", "Shade." ], [ 0, "moss", "Damp." ] ].map { |at, key, text| shelve(shelves[at], key, text) }
    assert_equal ferns.node_id, twin.node_id
    assert_equal 2, shelves.first.own_documents.count
    shelves.first.remove

    assert_equal [ twin.id ], @collection.documents_dataset.select_map(:id)
    assert_equal [ twin.node_id ], HTM.db[:nodes].where(namespace: @collection.namespace, deleted_at: nil).select_map(:id)
    assert_empty Document.where(id: [ ferns.id, moss.id ]).all
  end

  test "when the queue does not take the job, the reading is over and the source can be read again" do
    source = make_source
    [ ->(*) { raise ActiveRecord::StatementInvalid, "database is locked" }, false ].each do |answer|
      reading = ReadSourceJob.stub(:perform_later, answer) { source.check }
      assert_predicate reading.refresh, :failed?
      assert_match(/\AIt could not be begun: /, reading.error)
    end
    assert_predicate source.check, :queued?
  end

  def make_shelves = @collection ||= make_collection

  # A document in the memory, as a reading of the shelf leaves it
  def shelve(source, key, text)
    document = Document.receive(source, key, Htmseek::Document.new(title: "Plants", text:))
    without_models { Htmseek::Memory::Store.new(@collection).store(document, document.versions.last) }
    finish_steps(document)
  end

  test "no job is asked for by a check that is not stored in the end" do
    source = make_source
    Collections.stub(:taking_back, false) { HTM.db.transaction(savepoint: true, rollback: :always) { source.check } }

    assert_no_enqueued_jobs
  end
end
