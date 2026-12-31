require "test_helper"

class ReadingTest < ActiveSupport::TestCase
  def take(source, *keys)
    entries = keys.map { Htmseek::Entry.new(key: it.to_s, stamp: "1", document: Htmseek::Document.new(title: "Article #{it}", text: "About #{it}.")) }
    source.add_reading({}).take(Htmseek::Listing.new(entries:, complete: false))
  end

  test "an article that another source of the collection brought is not taken again, and belongs to both" do
    one, two = make_source("a"), make_source("b")
    take(one, 1, 2)
    reading = take(two, 2, 3)

    assert_equal [ 2, 1, 1, 0 ], [ reading.found, reading.present, reading.added, reading.left_over ]
    assert_equal %w[1 2 3], @collection.documents_dataset.order(:key).select_map(:key)
    assert_equal [ one.id, two.id ], Document.first(key: "2").source_ids
    assert_predicate reading, :finished?
  end

  test "what another collection has is new all the same" do
    take(make_source("a"), 1)
    reading = take(make_source("a", collection: make_collection), 1)

    assert_equal [ 0, 1 ], [ reading.present, reading.added ]
    assert_equal 2, Document.where(key: "1").exclude(collection_id: fixture_collection.id).count
  end

  test "what is above the limit comes with the next reading" do
    source = make_source(limit: 2)
    first, second = take(source, 1, 2, 3), take(source, 1, 2, 3)

    assert_equal [ [ 2, 1 ], [ 1, 0 ] ], [ first, second ].map { [ it.added, it.left_over ] }
  end

  test "reading the same feed again changes nothing" do
    source = make_source
    take(source, 1)

    assert_no_difference([ "Document.count", "Listing.count", "Version.count" ]) { take(source, 1) }
  end

  test "a document that the listing does not bring is fetched" do
    source = make_source
    reader = Object.new.tap { |one| one.define_singleton_method(:fetch) { |entry| Htmseek::Document.new(title: "Fetched", text: "No. #{entry.key}") } }
    source.add_reading({}).take(Htmseek::Listing.new(entries: [ Htmseek::Entry.new(key: "7") ], complete: true), reader:)

    assert_equal "Fetched", source.documents.first.title
  end

  # A reader that has one answer for each key
  def reader(**answers)
    Object.new.tap { |one| one.define_singleton_method(:fetch) { |entry| answers.fetch(entry.key.to_sym).then { it.is_a?(Exception) ? raise(it) : it } } }
  end

  def fetch_all(source, **answers)
    source.add_reading({}).take(Htmseek::Listing.new(entries: answers.keys.map { Htmseek::Entry.new(key: it.to_s) }, complete: true), reader: reader(**answers))
  end

  test "what is wrong with one document is a matter of that one, and it is tried again after an hour" do
    source  = make_source
    good    = Htmseek::Document.new(title: "Good", text: "Text.")
    reading = fetch_all(source, a: ArgumentError.new("odd\nand long"), b: good, c: good.with(title: " "), d: good.with(text: "nul \0"))

    assert_equal %w[b], source.documents_dataset.select_map(:key)
    assert_equal [ "finished", 4, 1, 3, 0 ], [ reading.state, reading.found, reading.added, reading.failed, reading.present ]
    assert_match(/\Aa: odd\z/, reading.error)
    again = -> { fetch_all(source, a: good, b: good, c: good, d: good).then { [ it.added, it.failed, it.skipped, it.present ] } }
    assert_equal [ 0, 0, 3, 1 ], again.call
    travel(61.minutes) { assert_equal [ 3, 0, 0, 1 ], again.call }
  end

  test "a document that is gone by then is not one that was found" do
    reading = fetch_all(make_source, a: Htmseek::Gone.new("gone"), b: Htmseek::Document.new(title: "Good", text: "Text."))

    assert_equal [ 1, 1, 0, nil ], [ reading.found, reading.added, reading.failed, reading.error ]
  end

  test "a document to skip has not failed, one said to be unchanged has until step 6.2 is done" do
    reading = fetch_all(make_source, a: Htmseek::Skip.new("no text in it"), b: Htmseek::UNCHANGED, c: Htmseek::Document.new(title: "Good", text: "Text."))

    assert_equal [ "finished", 3, 1, 1, 1, 0 ], [ reading.state, reading.found, reading.added, reading.failed, reading.skipped, reading.present ]
    assert_match(/\Ab: /, reading.error)
  end

  test "when the source is away the reading ends there" do
    assert_raises(Htmseek::Unavailable) { fetch_all(make_source, a: Htmseek::Unavailable.new("away")) }
  end

  test "documents with another stamp and another text are counted" do
    source = make_source
    take(source, 1, 2)
    entries = %w[1 2].map { |key| Htmseek::Entry.new(key:, stamp: key, document: Htmseek::Document.new(title: "New #{key}", text: "Other.")) }

    assert_equal 1, source.add_reading({}).take(Htmseek::Listing.new(entries:, complete: true)).changed
  end

  test "release_lost fails the readings whose job never came, not those that may still begin" do
    lost, fresh = make_source.then { [ it.add_reading(created_at: 2.hours.ago), it.add_reading({}) ] }
    Reading.release_lost

    assert_equal [ "failed", "The job that should read it never came" ], lost.refresh.then { [ it.state, it.error ] }
    assert_predicate fresh.refresh, :queued?
  end

  test "release_interrupted fails the readings that were running, not the queued ones" do
    running, queued = make_source.then { [ it.add_reading(state: "running"), it.add_reading({}) ] }
    Reading.release_interrupted

    assert_equal [ "failed", "Interrupted by a restart" ], running.refresh.then { [ it.state, it.error ] }
    assert_predicate queued.refresh, :queued?
  end

  test "a reading is begun once, and not when it was given up" do
    reading, given_up = make_source.then { [ it.add_reading({}), it.add_reading(created_at: 2.hours.ago) ] }
    Reading.release_lost

    assert_equal [ true, false, false ], [ reading.start, reading.start, given_up.start ]
    assert_equal %w[running failed], [ reading, given_up ].map { it.refresh.state }
  end

  test "while one reading goes on no other of the source begins" do
    one, two = make_source.then { [ it.add_reading({}), it.add_reading({}) ] }
    one.start

    assert_not two.start
    assert_equal [ "failed", "Another reading of this source was going on" ], two.refresh.then { [ it.state, it.error ] }
    assert make_source("b").add_reading({}).start
  end

  test "a reading whose source was removed is not begun" do
    reading = make_source.add_reading({})
    HTM.db[:htmseek_sources].where(id: reading.source_id).delete

    assert_not reading.start
  end
end
