require "test_helper"

# The states a document goes through on its way into the memory
class DocumentTest < ActiveSupport::TestCase
  test "claim takes the oldest importable document and notes when it began" do
    make_document 1, source: nil, collection: make_source.collection
    second = make_document(2, source: Source.first, error: "old")
    make_document 3, source: Source.first

    freeze_time do
      assert_equal second.id, Document.claim.id
      assert_equal [ Time.current, nil ], second.refresh.then { [ it.started_at, it.error ] }
    end
  end

  test "each is claimed once, across the collections" do
    one, two = make_document(1), make_document(2, source: make_source("b", collection: make_collection))

    assert_equal [ one.id, two.id, nil ], Array.new(3) { Document.claim&.id }
  end

  test "the collections have their turns, so that two documents do not wait behind two hundred of another" do
    big, small = make_source("big"), make_source("small", collection: make_collection)
    many = Array.new(200) { make_document("b#{it}", source: big).id }
    two  = Array.new(2) { make_document("s#{it}", source: small).id }

    assert_equal [ many[0], two[0], many[1], two[1], many[2] ], Array.new(5) { Document.claim.id }
  end

  test "the collection that was served longest ago is next, and of it the oldest document" do
    first, second = make_source("a"), make_source("b", collection: make_collection)
    late  = make_document(1, source: second)
    early = [ 2, 3 ].map { make_document(it, source: first) }
    first.collection.update(served_at: 1.minute.ago)
    second.collection.update(served_at: 2.minutes.ago)

    assert_equal [ late.id, second.collection_id ], Document.next_in_turn
    assert_equal [ late.id, early[0].id, early[1].id, nil ], Array.new(4) { Document.claim&.id }
    assert_operator second.collection.refresh.served_at, :<, first.collection.refresh.served_at
  end

  test "a document waits while all its sources are paused, when it failed, and when it was forgotten" do
    paused, going = make_source("a", paused: true), make_source("b")
    document = make_document(1, source: paused)
    make_document 2, source: going, now: :failed
    make_document 3, source: going, forgotten_at: Time.current, forgotten_by: "a@example.com"
    assert_nil Document.claim

    Listing.note(going.id, { document.id => nil })
    assert_equal document.id, Document.claim.id
  end

  test "release_interrupted makes what was at work wait again" do
    at_work, done = make_document(1, now: :storing, attempts: 2), make_document(2, now: :stored)

    assert_equal 1, Document.release_interrupted
    assert_equal [ nil, 2, true ], [ at_work.refresh.started_at, at_work.attempts, done.refresh.stored? ]
    assert_equal at_work.id, Document.claim.id
  end

  test "the ways out of an import" do
    one = make_document(1, now: :storing, attempts: 3)

    one.put_back("x" * 400)
    assert_equal [ "waiting", 300, nil ], [ state_of(one), one.error.size, one.started_at ]
    one.put_back
    assert_nil one.error
    one.fail_with(nil)
    assert_equal [ "failed", "" ], [ state_of(one), one.error ]
    one.retry
    assert_equal [ "waiting", nil, 0 ], [ state_of(one), one.error, one.attempts ]
    one.versions.last.current!
    one.stored!
    assert_equal [ "done", nil, 0 ], [ state_of(one), one.error, one.attempts ]
  end

  test "what became of a text says nothing about one that came meanwhile, and a new one is tried though the old one failed" do
    one = make_document(1, started_at: 1.minute.ago, attempts: 3)
    Version.receive(one, "Another text.")
    one.fail_with("too long")
    assert_equal [ "waiting", nil, 0 ], [ state_of(one), one.error, one.attempts ]

    one.fail_with("too long")
    one.revise(Htmseek::Document.new(title: one.title, text: "A third one."), replaces: false)
    assert_equal "waiting", state_of(one)
  end

  test "receive keeps what a source gave, and its text as the first version" do
    source = make_source
    given  = Htmseek::Document.new(title: "Sleep", text: "They slept.", address: "https://example.org/1", date: Date.new(2026, 1, 2), facets: { "room" => "Hall" },
                                   people: [ Htmseek::Person.new(name: "Ann Lee", places: [ "Oslo" ]) ])
    one    = Document.receive(source, "1", given).refresh

    assert_equal [ "Sleep", "https://example.org/1", Date.new(2026, 1, 2), "Hall", "waiting" ], [ one.title, one.address, one.date, one.facets["room"], state_of(one) ]
    assert_equal [ { "name" => "Ann Lee", "places" => [ "Oslo" ] } ], one.people.map { it.slice("name", "places") }
    assert_equal [ [ 1, "They slept.", false ] ], one.versions.map { [ it.number, it.text, it.current? ] }
    assert_empty one.node_ids
  end

  test "a facet that is not of its type is not stored, and the document says so" do
    source = make_source
    given  = Htmseek::Document.new(title: "Sleep", text: "They slept.", facets: { "room" => "Hall", "isbn" => { "no" => 1 } })
    one    = Document.receive(source, "1", given).refresh

    assert_equal({ "room" => "Hall" }, one.facets.to_h)
    assert_match(/ISBN was left out/, one.facet_notes.join)
    assert_empty Document.receive(source, "2", given.with(facets: {})).refresh.facet_notes
  end

  test "a facet that is worked out and has no value any more leaves the memory" do
    one  = remember_document("1", title: "Sleep", text: "They slept.", details: { "people" => [ { "name" => "Ann" } ] })
    kept = -> { HTM.db[:nodes].where(id: one.node_id).get(:metadata).to_h["authors"] }

    assert_equal [ "Ann" ], kept.call.to_a
    one.collection.within { Htmseek::Memory::Annotation.new(one).call { one.update(details: {}) } }
    assert_nil kept.call
  end

  test "only a web address is a link, whatever the source said" do
    assert_equal "https://books.example/12", Document.new(address: "https://books.example/12").web_address
    assert_equal %w[# # #], [ "javascript:alert(1)", "x\nhttps://example.org", nil ].map { Document.new(address: it).web_address }
  end
end
