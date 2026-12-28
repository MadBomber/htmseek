require "test_helper"

class ReadingTest < ActiveSupport::TestCase
  def take(source, *pmids)
    articles = Htmseek::Pubmed::Feed.parse(feed_xml(*pmids))
    entries  = articles.map { Htmseek::Entry.new(key: it.pmid, stamp: "1", document: it.document) }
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

  test "release_interrupted fails the readings that were running, not the queued ones" do
    running, queued = make_source.then { [ it.add_reading(state: "running"), it.add_reading({}) ] }
    Reading.release_interrupted

    assert_equal [ "failed", "Interrupted by a restart" ], running.refresh.then { [ it.state, it.error ] }
    assert_predicate queued.refresh, :queued?
  end
end
