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
      assert_enqueued_jobs(1, only: CheckFeedJob) { reading = source.check }
      assert_no_enqueued_jobs(only: CheckFeedJob) { assert_equal reading, source.check }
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
    done, _mine, shared = make_document(1, source: one, state: "imported"), make_document(2, source: one), make_document(3, source: one)
    Listing.note(two.id, { shared.id => nil })
    one.remove

    assert_equal [ done.id, shared.id ], @collection.documents_dataset.order(:id).select_map(:id)
  end

  test "no job is asked for by a check that is not stored in the end" do
    source = make_source
    Collections.stub(:taking_back, false) { HTM.db.transaction(savepoint: true, rollback: :always) { source.check } }

    assert_no_enqueued_jobs
  end
end
