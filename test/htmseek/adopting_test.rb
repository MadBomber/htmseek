require "test_helper"
require "support/whole_lists"

# What a plugin whose documents are older than the collections has taken over: said as values, written by the core
class AdoptingTest < ActiveSupport::TestCase
  include WholeLists

  Adopting   = Htmseek::Adopting
  COLLECTION = { slug: "old-shelf", name: "Old shelf", domain: "general", public: true, namespace: "adopting-test", answers_namespace: "adopting-answers" }.freeze
  AT         = Time.utc(2026, 12, 1, 10)

  setup do
    @node = HTM.db[:nodes].insert(namespace: "adopting-test", content: "Ferns\n\nThey like shade.", content_hash: "f" * 64, metadata: Sequel.pg_jsonb({ "room" => "hall", "shelved" => "north" }))
    @documents = [ document("ferns", memory: @node), document("mosses", memory: @node), document("lost", memory: 999_999_999),
                   document("new", waiting: { attempts: 2, error: "why", failed_at: AT }) ]
  end

  def document(key, **more) = Adopting::Document.new(key:, title: key.capitalize, text: "They like shade.", date: Date.new(2026, 11, 30), facets: { "room" => "hall" }, stamp: "s-#{key}", created_at: AT, imported_at: AT, **more)

  def adopting(**) = Adopting.new(collection: COLLECTION, kind: "shelf", **)

  def adopt(with = adopting)
    with.call(sources: [ Adopting::Source.new(ref: 7, name: "Hall", where: "HALL", overrides: { "limit" => 5 }, paused: true) ], documents: @documents,
              listings: %w[ferns mosses lost].map { Adopting::Listed.new(source: 7, key: it, at: AT) },
              readings: [ Adopting::Read.new(source: 7, trigger: "schedule", state: "finished", found: 3, added: 2, finished_at: AT, created_at: AT) ])
  end

  def collection = Collection.first(slug: "old-shelf")
  def documents  = collection.documents_dataset.as_hash(:key)

  test "a document has the number of its memory, its text as the first version, and is found" do
    report = adopt
    ferns  = documents["ferns"]

    assert_equal({ sources: 1, documents: 4, listings: 3, readings: 1 }, report.counts)
    assert_equal [ @node, [ @node ], true, "They like shade.", "hall", "shelf" ], [ ferns.id, ferns.node_ids, ferns.stored?, ferns.versions.first.text, ferns.facets["room"], ferns.kind ]
    assert_equal [ 1, [ @node ] ], total_and_listed(collection.refresh, "f=facet.room.hall")
  end

  test "of two documents with one memory the second gets a new number; one whose memory is gone waits; one that failed stays so" do
    report = adopt
    mosses = documents["mosses"]

    assert_equal [ [ [ "mosses", @node, mosses.id ] ], %w[lost] ], [ report.shared, report.missing ]
    assert_operator mosses.id, :>, @node
    assert_equal %w[waiting failed], documents.values_at("lost", "new").map { state_of(it) }
    assert_equal [ 2, "why" ], documents["new"].values.values_at(:attempts, :error)
  end

  test "a source has what was listed and read, and is known again by its place however that is written" do
    adopt
    source = collection.sources.first

    assert_equal [ "Hall", "shelf", 5, true, %w[ferns lost mosses], %w[finished], %w[s-ferns s-lost s-mosses] ],
                 [ source.name, source.kind, source.limit, source.paused?, source.documents_dataset.select_order_map(:key), source.readings_dataset.select_map(:state),
                   Listing.where(source_id: source.id).select_order_map(:stamp) ]
    source.update(name: "Corridor", where: "hall")
    assert_equal 0, adopt(adopting(same_place: :downcase.to_proc)).counts[:sources]
    assert_equal 1, adopt.counts[:sources], "without it the place is another one"
  end

  test "what the memory knows is what an enricher gave, with the terms of the vocabularies that were asked for" do
    term = HTM.db[:vocabulary_terms].insert(vocabulary: "beds", external_id: "N", label: "North bed", path: "beds:north-test", names: Sequel.pg_array([ "north bed" ], :text))
    HTM.db[:node_tags].insert(node_id: @node, tag_id: HTM.db[:tags].insert(name: "beds:north-test", vocabulary_term_id: term))
    seen  = []
    gifts = lambda do |document, memory|
      seen << [ document.key, memory&.terms ]
      memory ? { "stickers" => { "facets" => { "shelved" => memory.metadata["shelved"] } } } : {}
    end
    adopt(adopting(vocabularies: %w[beds], gifts:))
    ferns = documents["ferns"]

    assert_includes seen, [ "ferns", [ { "vocabulary" => "beds", "code" => "N", "name" => "North bed" } ] ]
    assert_includes seen, [ "lost", nil ]
    assert_equal [ { "room" => "hall", "shelved" => "north" }, { "room" => "hall" }, %w[stickers] ], [ ferns.facets, ferns.own["facets"], ferns.enrichments_dataset.done.select_map(:enricher) ]
    assert_empty documents["lost"].enrichments
  end

  test "a second time changes nothing, and tells of nothing" do
    adopt
    before = everything

    assert_equal [ { sources: 0, documents: 0, listings: 0, readings: 0 }, {} ], adopt.then { [ it.counts, it.repaired ] }
    assert_equal before, everything
  end

  test "what an earlier time mixed is taken apart, and a listing without a stamp gets one" do
    adopt
    ferns = documents["ferns"]
    ferns.update(facets: Sequel.pg_jsonb("room" => "hall", "shelved" => "north"))
    Listing.where(document_id: ferns.id).update(stamp: nil)
    apart = ->(own) { [ { **own, "facets" => own["facets"].except("shelved") }, own["facets"].key?("shelved") ? { "stickers" => { "facets" => own["facets"].slice("shelved") } } : {} ] }

    assert_equal({ "stickers" => 1, "stamps" => 1 }, adopt(adopting(apart:)).repaired)
    ferns.refresh
    assert_equal [ { "room" => "hall", "shelved" => "north" }, { "room" => "hall" }, "s-ferns" ], [ ferns.facets, ferns.own["facets"], Listing.first(document_id: ferns.id).stamp ]
    assert_empty adopt(adopting(apart:)).repaired
  end

  test "a collection of that name that was made by hand is left alone, and it says what to do" do
    mine  = make_collection("Old shelf")
    error = assert_raises(Adopting::Refused) { adopt }

    assert_equal [ "old-shelf", 0 ], [ mine.slug, mine.documents_dataset.count ]
    assert_match "made by hand, in the namespace htmseek/old-shelf", error.message
    assert_match "are in adopting-test", error.message
  end

  test "a document of another kind with the same key is another document: it gets no listing and is not taken for the one" do
    mine   = Collection.create(**COLLECTION)
    before = Document.create(collection_id: mine.id, kind: "leaflet", key: "ferns", title: "Of another plugin")
    assert_equal 4, adopt.counts[:documents]
    after  = Document.create(collection_id: mine.id, kind: "leaflet", key: "mosses", title: "Of another plugin")

    assert_equal 0, adopt.counts.values.sum
    assert_equal %w[shelf], Document.where(id: Listing.select(:document_id)).distinct.select_map(:kind)
    assert_equal [ "Of another plugin" ] * 2, [ before, after ].map { it.refresh.title }
  end

  test "a source of another kind is not this one, at the same place or not" do
    mine  = Collection.create(**COLLECTION)
    other = Source.dataset.insert(collection_id: mine.id, kind: "leaflet", name: "Leaflets", where: "HALL", every_hours: 24, created_at: AT, updated_at: AT)
    report = adopt

    assert_equal 1, report.counts[:sources]
    assert_equal [ 0, 3 ], [ other, collection.sources_dataset.first(kind: "shelf").id ].map { Listing.where(source_id: it).count }
  end

  test "a source of another kind with the name is in the way, and it says so" do
    mine = Collection.create(**COLLECTION)
    Source.dataset.insert(collection_id: mine.id, kind: "leaflet", name: "Hall", where: "elsewhere", every_hours: 24, created_at: AT, updated_at: AT)
    error = assert_raises(Adopting::Refused) { adopt }

    assert_match "has a source \"Hall\" that is not of the kind shelf", error.message
    assert_equal 0, mine.documents_dataset.count
  end

  test "the namespace of a collection that is not the one asked for is refused: another plugin may say the same one" do
    theirs = make_collection("Somebody's own", slug: "their-own", namespace: "adopting-test")
    error  = assert_raises(Adopting::Refused) { adopt }

    assert_match "is that of the collection \"Somebody's own\" (/c/their-own), which is not \"Old shelf\" (/c/old-shelf) and has nothing of the kind shelf", error.message
    assert_equal [ 0, 0, nil ], [ theirs.documents_dataset.count, theirs.sources_dataset.count, Collection.first(slug: "old-shelf") ]
  end

  test "the one asked for is known by its address, by its name, or by what it has of the kind when both were changed" do
    adopt
    collection.update(name: "Shelf of old", slug: "shelf-of-old")
    assert_equal 0, adopt.counts.values.sum, "it has documents of the kind"

    by_slug = make_collection("Another name", slug: "leaflets", namespace: "adopting-two")
    by_name = make_collection("old LEAFLETS", namespace: "adopting-three")
    [ [ "adopting-two", by_slug ], [ "adopting-three", by_name ] ].each do |namespace, made|
      Adopting.new(collection: { **COLLECTION, slug: "leaflets", name: "Old leaflets", namespace: }, kind: "shelf").call(documents: [ document("one") ])
      assert_equal 1, made.documents_dataset.count
    end
  end

  test "of a document that waits only what is meant is written" do
    waiting = { attempts: 2, error: "why", failed_at: AT, title: "Another title", forgotten_at: AT, collection_id: 0 }
    adopting.call(documents: [ document("new", waiting:) ])

    assert_equal [ "New", nil, 2, "why" ], documents["new"].values.values_at(:title, :forgotten_at, :attempts, :error)
  end

  test "an old file is read by table, times as UTC, and a table that is not there is empty" do
    Dir.mktmpdir do |folder|
      file = File.join(folder, "old.sqlite3")
      Sequel.sqlite(file) do |db|
        db.create_table(:feeds) { primary_key :id; String :name; DateTime :created_at }
        db[:feeds].multi_insert([ { id: 2, name: "b", created_at: nil }, { id: 1, name: "a", created_at: Sequel.lit("'2026-12-01 10:00:00'") } ])
      end
      old = Adopting::OldFile.new(file)

      assert_equal [ %w[a b], Time.utc(2026, 12, 1, 10), [] ], [ old.rows(:feeds).map { it["name"] }, old.rows(:feeds).first["created_at"], old.rows(:articles) ]
    end
    assert_equal ActiveRecord::Base.connection_db_config.database, Adopting::OldFile.own
  end

  test "pages from before become those of the collection, once" do
    Dir.mktmpdir do |folder|
      File.write(File.join(folder, "20260101-120000-abcdef.json"), "{}")

      assert_equal [ 1, 0 ], Array.new(2) { Adopting.move_pages("old-shelf", folder:) }
      assert_path_exists File.join(folder, "old-shelf", "20260101-120000-abcdef.json")
    end
  end

  test "it says whether the memory has the tables, and which database it is" do
    assert_equal [ true, HTM.db.opts[:database] ], [ Adopting.ready?, Adopting.into ]
  end

  private
    def everything = %i[htmseek_collections htmseek_sources htmseek_documents htmseek_enrichments htmseek_versions htmseek_pieces htmseek_listings htmseek_readings nodes].to_h { [ it, HTM.db[it].order(:id).all ] }
end
