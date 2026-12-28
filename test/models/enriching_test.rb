require "test_helper"
require "support/shelves"

# What enrichers do in a collection, with the watering of the shelf
class EnrichingTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include Shelves

  setup do
    @collection = make_collection("Beds", domain: "garden")
    @source     = attach_shelf
  end

  def watering(collection = @collection) = Htmseek::Enriching.find(collection, "watering")

  def fill(count = 3)
    put(**(1..count).to_h { [ :"plant#{it}", "Plant number #{it}." ] })
    read
  end

  def coverage = watering.coverage.then { [ it.documents, it.done, it.waiting, it.failed ] }

  # Asks about all that is due
  def enrich = watering.take.map { Htmseek::Enriching::Batch.new(watering, it).call }

  def beds!
    HTM.db[:vocabulary_terms].insert(vocabulary: "beds", external_id: "B1", label: "North bed", path: "beds:north-bed", names: Sequel.pg_array([ "north bed" ], :text))
  end

  def tags_of(document) = HTM.db[:tags].where(id: HTM.db[:node_tags].where(node_id: document.node_id, deleted_at: nil).select(:tag_id)).select_map(:name)

  test "it runs in a garden only" do
    other = make_collection("Books", domain: "general")
    attach_shelf(collection: other)

    assert_equal "watering", watering.about.name
    assert_nil watering(other)
  end

  test "each document that is in the memory is asked about once, in batches" do
    fill
    Document.receive(@source, "later", Htmseek::Document.new(title: "Later", text: "Waits."))
    assert_equal [ 3, 0, 3, 0 ], coverage
    assert_equal [ 2, 1 ], watering.take.map(&:size)
    assert_empty watering.take, "they are given to somebody"

    travel(2.hours) { enrich }
    assert_equal [ 3, 3, 0, 0 ], coverage
    assert_equal 100, watering.coverage.percent
    assert_equal true, book("plant1").details["watered"]
    assert_empty watering.take
  end

  test "terms are tags when HTM has the vocabulary, and else it is said" do
    fill(1)
    enrich
    assert_match(/vocabulary beds is not in this database/, watering.coverage.said)
    assert_equal [ "B1" ], book("plant1").terms.map { it["code"] }

    beds!
    books["plant1"][:room] = "hall"
    read
    assert_includes tags_of(book("plant1")), "beds:north-bed"
  end

  test "asked again, it does all once more" do
    beds!
    fill(1)
    enrich
    assert_nil watering.coverage.said
    assert_equal 1, watering.restart
    assert_equal [ 1, 0, 1, 0 ], coverage
    enrich
    assert_equal [ 1, 1, 0, 0 ], coverage
  end

  test "later means in as many hours as the enricher says" do
    Htmseek::Shelf.dry << "plant1"
    fill(1)
    enrich
    Htmseek::Shelf.dry.clear
    assert_empty watering.take
    travel(61.minutes) { enrich }
    assert_equal [ 1, 1, 0, 0 ], coverage
  end

  test "while nothing can be reached all of them wait, however often" do
    fill(1)
    Htmseek::Shelf.down!
    5.times { |n| travel((n * 2).hours) { assert_kind_of Htmseek::Unavailable, enrich.first } }
    assert_equal [ 1, 0, 1, 0 ], coverage
    assert_match(/cannot be reached/, watering.coverage.said)
  end

  test "an enricher with a fault is asked three times" do
    fill(1)
    3.times { |n| travel((n * 2).hours) { Htmseek::Shelf::Watering.stub(:new, ->(*) { raise ArgumentError, "odd" }) { enrich } } }
    assert_equal [ 1, 0, 0, 1 ], coverage
    assert_match(/ArgumentError: odd/, watering.coverage.said)
  end

  # Has the watering cope with all but plant2
  #
  # @param method [Symbol] in which it does not
  def without_plant2(method)
    asks    = Htmseek::Shelf::Watering.instance_method(method)
    stopped = ->(watering, given) { Array(given).any? { it.key == "plant2" } ? raise(ArgumentError, "odd") : asks.bind_call(watering, given) }
    Htmseek::Shelf::Watering.define_method(method) { |given| stopped.call(self, given) }
    yield
  ensure
    Htmseek::Shelf::Watering.define_method(method, asks)
  end

  %i[needs? call].each do |method|
    test "a document that spoils #{method} counts against itself only" do
      fill
      without_plant2(method) { assert_equal [ "odd" ], enrich.compact.map(&:message) }
      assert_equal [ 3, 2, 1, 0 ], coverage
      assert_equal({ "plant2" => 1 }, Enrichment.where(document_id: @collection.documents_dataset.select(:id)).exclude(attempts: 0).as_hash(:document_id, :attempts).transform_keys { Document[it].key })
    end
  end

  test "while the database does not answer, nothing is held against a document" do
    fill(1)
    Htmseek::Shelf::Watering.stub(:new, ->(*) { raise Sequel::PoolTimeout, "busy" }) { assert_kind_of Sequel::PoolTimeout, enrich.first }
    assert_equal [ 0 ], Enrichment.where(document_id: book("plant1").id, enricher: "watering").select_map(:attempts)
    travel(2.hours) { enrich }
    assert_equal [ 1, 1, 0, 0 ], coverage
  end

  test "whoever reads the memory is told once for a quick batch, and of the rest some seconds later" do
    fill(2)
    was = travel(1.minute) { @collection.refresh.revision }
    travel(2.minutes) do
      enrich
      assert_equal [ was + 1, true ], @collection.refresh.values.values_at(:revision, :untold)
    end
    travel(3.minutes) { assert_equal was + 2, @collection.refresh.revision }
  end

  test "what was written before a batch broke off has raised the revision" do
    fill(3)
    batch = Htmseek::Enriching::Batch.new(watering, watering.take.flatten)
    was   = travel(1.minute) { @collection.refresh.revision }
    lock  = HTM::NodeMerge.method(:lock)
    locks = 0
    second_fails = ->(*) { (locks += 1) == 2 ? raise(Sequel::DatabaseLockTimeout, "locked") : lock.call }

    travel(2.minutes) do
      HTM::NodeMerge.stub(:lock, second_fails) { assert_kind_of Sequel::DatabaseLockTimeout, batch.call }
      assert_equal [ true, nil ], %w[plant1 plant2].map { book(it).details["watered"] }
      assert_equal was + 1, @collection.refresh.revision
    end
  end

  test "a new text is asked about again, and what was said is kept until then" do
    fill(1)
    enrich
    put(plant1: "Plant number one.")
    read
    assert_equal [ 1, 0, 1, 0 ], coverage
    assert_equal true, book("plant1").details["watered"]
  end

  test "what the source says beside the text does not take away what an enricher gave" do
    fill(1)
    enrich
    books["plant1"][:room] = "hall"
    read
    document = book("plant1")
    assert_equal [ "hall", true, [ "B1" ] ], [ document.facets["room"], document.details["watered"], document.terms.map { it["code"] } ]
    assert_equal [ 1, 1, 0, 0 ], coverage
  end

  test "nothing is written of a document that was forgotten or has another text meanwhile" do
    fill(2)
    ids   = watering.take.flatten
    batch = Htmseek::Enriching::Batch.new(watering, ids)
    Htmseek::Memory::Store.new(@collection).forget(book("plant1"), by: "ann@example.org")
    put(plant2: "Another plant.")
    read
    batch.call
    assert_equal [ nil, nil ], %w[plant1 plant2].map { book(it).details["watered"] }
  end

  test "an extension that is there lets its enricher run, with facets in the memory" do
    fill(1)
    work = Htmseek::Enriching.find(@collection, "stickers")
    work.take.each { Htmseek::Enriching::Batch.new(work, it).call }
    assert_equal [ true, true ], [ book("plant1").facets["sticker"], beside("plant1")["sticker"] ]
  end

  test "the jobs find what is due and do it" do
    fill
    perform_enqueued_jobs(only: [ FindEnrichingJob, EnrichJob ]) { FindEnrichingJob.perform_later }
    assert_equal [ 3, 3, 0, 0 ], coverage
    assert_nil EnrichJob.perform_now(@collection.id, "gone", [ 1 ])
  end

  test "what goes wrong with one collection stays with it" do
    fill(1)
    first = make_collection("Aside", domain: "garden")
    all   = Htmseek::Enriching.method(:all)
    Htmseek::Enriching.stub(:all, ->(collection) { collection.id == first.id ? raise("odd") : all.unbind.bind_call(Htmseek::Enriching, collection) }) { FindEnrichingJob.perform_now }
    assert_enqueued_with(job: EnrichJob)
  end

  Gift = Htmseek::Enriching::Gift

  test "a facet that an enricher gives and that is not of its type is left out, and told" do
    given, notes = Gift.typed(Htmseek::Enrichment.new(facets: { "year" => "soon", "room" => 5 }, details: { "x" => 1 }), "shelf")

    assert_equal [ { "room" => "5" }, { "x" => 1 } ], [ given.facets, given.details ]
    assert_equal [ "Year was left out: \"soon\" is no number." ], notes
  end

  test "what an enricher gives is added to what the source brought" do
    own  = { "facets" => { "a" => 1 }, "details" => { "people" => [ { "name" => "Ann", "places" => [] } ], "x" => 1 } }
    gave = Gift.plain(Htmseek::Enrichment.new(facets: { "b" => 2 }, people: [ Htmseek::Person.new(name: "Ann", places: [ "Rome" ]), Htmseek::Person.new(name: "Bo") ]))
    both = Gift.add(own, gave)

    assert_equal({ "a" => 1, "b" => 2 }, both["facets"])
    assert_equal [ { "name" => "Ann", "places" => [ "Rome" ] } ], both["details"]["people"]
    assert_equal gave["people"], Gift.people([], gave["people"])
    assert_equal 1, both["details"]["x"]
  end
end
