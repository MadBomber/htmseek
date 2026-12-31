require "test_helper"
require "support/shelves"
require "support/lock_order"

# HTM's lock comes before that of any document, whatever changes a memory
class ReadingLockOrderTest < ActiveSupport::TestCase
  include Shelves
  include LockOrder

  self.takes_back = false
  self.use_transactional_tests = false

  # The robots go with the rest, so no instance that has one may stay
  teardown do
    MemoryFixture.new.load!(replace: true)
    Htmseek::Memory.reset!
  end

  test "a document that is locked first is noticed" do
    @source = attach_shelf
    put(ferns: "Shade.")
    read
    assert_raises(Minitest::Assertion) do
      watching_locks { HTM.db.transaction { book("ferns").lock! && Htmseek::Memory::Store.new(@collection).forget(book("ferns"), by: "ann@example.org") } }
    end
  end

  test "readings, imports, enrichers and people take the locks in the same order" do
    @collection = make_collection("Beds", domain: "garden")
    @source     = attach_shelf(when_changed: "replace", when_deleted: "forget")
    taken       = watching_locks do
      put(ferns: "Shade.", hostas: "Slugs.", moss: "Damp.")
      read
      Htmseek::Enriching.all(@collection).each { |work| work.take.each { Htmseek::Enriching::Batch.new(work, it).call } }
      put(ferns: "Damp shade.", ivy: "Walls.")
      gone = books.delete("moss")
      read
      books["moss"] = gone
      read
      books.clear
      read.confirm(by: "ann@example.org")
      @source.remove
    end
    assert_operator taken, :>, 10
  end

  test "so does a source that lists what another has brought to the memory" do
    one, two = make_source("a"), make_source("b")
    document = remember_document(1, source: one)
    entry    = Htmseek::Entry.new(key: "1", document: Htmseek::Document.new(title: "Article 1", text: "About 1."))

    watching_locks { two.add_reading({}).take(Htmseek::Listing.new(entries: [ entry ], complete: false)) }
    assert_equal [ one.id, two.id ], document.source_ids
  end
end
