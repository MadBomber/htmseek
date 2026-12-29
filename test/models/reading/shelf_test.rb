require "test_helper"
require "support/shelves"

# Reading a source again and again, with each choice of what becomes of changed and deleted documents
class ReadingShelfTest < ActiveSupport::TestCase
  include Shelves

  def counts(reading) = reading.values.values_at(:found, :added, :changed, :gone)

  [ "keep a version", "replace" ].product(%w[keep forget]).each do |when_changed, when_deleted|
    test "a book is added, edited and removed: #{when_changed}, #{when_deleted}" do
      @source = attach_shelf(when_changed:, when_deleted:)
      put(ferns: "Ferns like shade.", hostas: "Hostas are eaten by slugs.")
      assert_equal [ 2, 2, 0, 0 ], counts(read)
      assert_equal [ 2, 0, 0, 0 ], counts(read)

      put(ferns: "Ferns like damp shade.")
      assert_equal [ 2, 0, 1, 0 ], counts(read)
      assert_equal 1, remembered("ferns").size
      assert_match(/damp/, remembered("ferns").first)
      assert_equal when_changed == "replace" ? [ 2 ] : [ 1, 2 ], book("ferns").versions_dataset.order(:number).select_map(:number)

      books.delete("ferns")
      assert_equal [ 1, 0, 0, 1 ], counts(read)
      assert_equal when_deleted == "forget", book("ferns").forgotten?
      assert_equal when_deleted == "forget" ? 0 : 1, remembered("ferns").size
      assert_equal [ 1, 0, 0, 0 ], counts(read)

      put(ferns: "Ferns like damp shade.")
      read
      assert_not book("ferns").forgotten?
      assert_match(/damp/, remembered("ferns").sole)
    end

    test "what a person forgot stays away until it is restored: #{when_changed}, #{when_deleted}" do
      @source = attach_shelf(when_changed:, when_deleted:)
      put(ferns: "Ferns like shade.", hostas: "Hostas are eaten by slugs.")
      read
      store = Htmseek::Memory::Store.new(@collection)
      store.forget(book("ferns"), by: "ann@example.org")
      put(ferns: "Ferns like damp shade.")
      assert_equal [ 2, 0, 0, 0 ], counts(read)
      books.delete("ferns")
      read
      put(ferns: "Ferns like damp shade.")
      read
      assert_equal "ann@example.org", book("ferns").forgotten_by
      assert_empty remembered("ferns")

      store.restore(book("ferns"))
      assert_match(/like shade/, remembered("ferns").sole)
      assert_equal 1, read.changed
      assert_match(/damp/, remembered("ferns").sole)
    end
  end

  test "a source has the choice of its plugin unless it has its own" do
    @source = attach_shelf
    assert_equal %w[replace forget], Source::POLICIES.map { @source.policy(it) }
    @source.update(own_settings: { when_deleted: "keep" })
    assert_equal [ "replace", "keep", false ], [ @source.policy("when_changed"), @source.policy("when_deleted"), @source.own?("when_changed") ]
    @source.update(own_settings: { when_deleted: "" })
    assert_equal "forget", @source.refresh.policy("when_deleted")
  end

  test "a listing that does not name everything loses nothing" do
    @source = attach_shelf
    put(ferns: "Shade.", hostas: "Slugs.")
    read
    Htmseek::Shelf.complete = false
    books.delete("ferns")

    assert_equal [ 1, 0, 0, 0 ], counts(read)
    assert_not book("ferns").forgotten?
  end

  test "while the source is down nothing is changed" do
    @source = attach_shelf
    put(ferns: "Shade.")
    read
    Htmseek::Shelf.down!

    assert_raises(Htmseek::Unavailable) { read }
    assert_equal "done", state_of(book("ferns"))
  end

  test "an empty listing is held, and asks until somebody says what is right" do
    @source = attach_shelf
    put(ferns: "Shade.", hostas: "Slugs.")
    read
    kept = books.dup
    books.clear
    reading = read

    assert_equal [ true, 0, 2 ], [ reading.held?, reading.gone, reading.missing.count ]
    assert_equal reading.id, @source.held_reading.id
    assert reading.dismiss(by: "ann@example.org")
    assert_nil @source.held_reading
    assert_equal 0, reading.confirm(by: "bob@example.org")
    assert_equal %w[kept ann@example.org], reading.values.values_at(:decision, :decided_by)

    assert_equal 2, read.confirm(by: "bob@example.org")
    assert_equal [ 2, "gone" ], @source.last_reading.values.values_at(:gone, :decision)
    assert_equal [ true, true ], %w[ferns hostas].map { book(it).forgotten? }

    books.replace(kept)
    read
    assert_equal [ false, false ], %w[ferns hostas].map { book(it).forgotten? }
  end

  test "another title is another text, as the memory begins with it; what is said beside is changed at once" do
    @source = attach_shelf(when_changed: "keep a version")
    put(ferns: "Shade.")
    read
    books["ferns"][:room] = "hall"
    assert_equal 0, read.changed
    assert_equal [ "hall", "hall", 1 ], [ book("ferns").facets["room"], beside("ferns")["room"], book("ferns").versions.size ]

    books["ferns"][:title] = "All ferns"
    assert_equal 1, read.changed
    assert_equal "All ferns", book("ferns").title
    assert_match(/All ferns/, remembered("ferns").sole)
  end

  test "a new text that comes while the old one is being stored waits afterwards" do
    @source = attach_shelf
    put(ferns: "Shade.")
    @source.add_reading({}).take(@source.reader.list)
    document = Document.claim
    put(ferns: "Damp shade.")
    @source.add_reading({}).take(@source.reader.list)
    assert_nil Document.claim, "somebody is at it"

    without_models { Htmseek::Memory::Store.new(@collection).store(document, document.versions_dataset.first(number: 1)) }
    finish_steps(document)
    assert_equal [ true, "waiting", document.id ], [ document.stored?, state_of(document), Document.claim.id ]
  end

  test "a changed book that cannot be fetched is changed the next time" do
    @source = attach_shelf
    put(ferns: "Shade.")
    read
    books["ferns"] = { title: " ", text: "Odd." }
    assert_equal [ 0, 1 ], read.values.values_at(:changed, :failed)
    put(ferns: "Damp shade.")
    assert_equal 1, read.changed
  end

  test "a document is forgotten when the last source that lists it has it no more" do
    one, two = make_source("a"), make_source("b")
    [ one, two ].each { it.update(own_settings: { when_deleted: "forget" }) }
    entry  = Htmseek::Entry.new(key: "1", stamp: "1", document: Htmseek::Document.new(title: "Naps", text: "Good."))
    filler = Htmseek::Entry.new(key: "2", stamp: "1", document: Htmseek::Document.new(title: "Rest", text: "Too."))
    take   = ->(source, *entries) { source.add_reading({}).take(Htmseek::Listing.new(entries:, complete: true)) }
    [ one, two ].each { |source| take.(source, entry, filler) }

    assert_equal 1, take.(one, filler).gone
    assert_not Document.first(collection_id: @collection.id, key: "1").forgotten?
    take.(two, filler)
    assert_equal "source:#{two.id}", Document.first(collection_id: @collection.id, key: "1").forgotten_by
    take.(one, entry, filler)
    assert_not Document.first(collection_id: @collection.id, key: "1").forgotten?
  end

  test "a person who forgets a document while a source brings it back is right" do
    @source = attach_shelf
    put(ferns: "Shade.", hostas: "Slugs.")
    read
    store = Htmseek::Memory::Store.new(@collection)
    store.forget(book("ferns"), by: @source.signature)
    found = book("ferns")
    store.forget(book("ferns"), by: "ann@example.org")

    store.restore(found, by: @source.signature)
    assert_equal "ann@example.org", book("ferns").forgotten_by
    assert_empty remembered("ferns")
    store.restore(found)
    assert_not book("ferns").forgotten?
  end

  # The shelf lists its books, and then some cannot be fetched any more
  def read_while_these_go(*keys)
    listing = @source.reader.list
    keys.each { books.delete(it) }
    @source.add_reading({}).take(listing).tap { import }.refresh
  end

  test "books that go between the listing and the fetching are lost as if they had not been listed" do
    @source = attach_shelf
    put(ferns: "Shade.", hostas: "Slugs.")
    read
    put(ferns: "Damp shade.")
    assert_equal [ 1, 0, 0, 1 ], counts(read_while_these_go("ferns"))
    assert_equal @source.signature, book("ferns").forgotten_by
  end

  test "when most of them go before they are fetched, nothing is forgotten and somebody is asked" do
    @source = attach_shelf
    keys    = (1..12).map { "book#{it}" }
    put(**keys.to_h { [ it.to_sym, "Text." ] })
    read
    put(**keys.first(8).to_h { [ it.to_sym, "Other text." ] })
    reading = read_while_these_go(*keys.first(8))

    assert_equal [ true, 0, 4, 8 ], [ reading.held?, reading.gone, reading.found, reading.missing.count ]
    assert_equal 12, @collection.documents_dataset.live.count
    assert_equal 8, reading.confirm(by: "ann@example.org")
  end

  test "a book that says it is gone when it is fetched is lost, also with a listing that does not name everything" do
    @source = attach_shelf
    put(ferns: "Shade.", hostas: "Slugs.")
    read
    Htmseek::Shelf.complete = false
    put(ferns: "Damp shade.")

    assert_equal [ 1, 0, 0, 1 ], counts(read_while_these_go("ferns"))
    assert_equal [ true, false ], %w[ferns hostas].map { book(it).forgotten? }
  end

  test "a source that has a document no more is one that it came from, and no more one that has it" do
    @source = attach_shelf(when_deleted: "keep")
    put(ferns: "Shade.", hostas: "Slugs.")
    read
    assert_equal [ @source.id ], beside("ferns")["source_ids"]
    books.delete("ferns")
    read
    assert_equal [ [], [ @source.id ], [] ], [ book("ferns").source_ids, book("ferns").all_source_ids, beside("ferns")["source_ids"] ]
    put(ferns: "Shade.")
    read
    assert_equal [ @source.id ], beside("ferns")["source_ids"]
  end
end
