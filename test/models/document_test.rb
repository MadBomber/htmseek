require "test_helper"

# The states a document goes through on its way into the memory
class DocumentTest < ActiveSupport::TestCase
  test "claim takes the oldest importable document and notes when it began" do
    make_document 1, source: nil, collection: make_source.collection
    second = make_document(2, source: Source.first, error: "old")
    make_document 3, source: Source.first

    freeze_time do
      assert_equal second.id, Document.claim.id
      assert_equal [ "importing", Time.current, nil ], second.refresh.then { [ it.state, it.started_at, it.error ] }
    end
  end

  test "each is claimed once, across the collections" do
    one, two = make_document(1), make_document(2, source: make_source("b", collection: make_collection))

    assert_equal [ one.id, two.id, nil ], Array.new(3) { Document.claim&.id }
  end

  test "a document waits while all its sources are paused, when it failed, and when it was forgotten" do
    paused, going = make_source("a", paused: true), make_source("b")
    document = make_document(1, source: paused)
    make_document 2, source: going, state: "failed"
    make_document 3, source: going, forgotten_at: Time.current, forgotten_by: "a@example.com"
    assert_nil Document.claim

    Listing.note(going.id, { document.id => nil })
    assert_equal document.id, Document.claim.id
  end

  test "release_interrupted makes what was at work wait again" do
    at_work, done = make_document(1, state: "importing", attempts: 2), make_document(2, state: "imported")

    assert_equal 1, Document.release_interrupted
    assert_equal [ "waiting", 2, "imported" ], [ at_work.refresh.state, at_work.attempts, done.refresh.state ]
  end

  test "the ways out of an import" do
    one = make_document(1, state: "importing", attempts: 3)

    one.put_back("x" * 400)
    assert_equal [ "waiting", 300 ], [ one.state, one.error.size ]
    one.put_back
    assert_nil one.error
    one.fail_with(nil)
    assert_equal [ "failed", "" ], [ one.state, one.error ]
    one.retry
    assert_equal [ "waiting", nil, 0 ], [ one.state, one.error, one.attempts ]
    one.imported!
    assert_equal [ "imported", nil ], [ one.state, one.error ]
    assert_not_nil one.imported_at
  end

  test "receive keeps what a source gave, and its text as the first version" do
    source = make_source
    given  = Htmseek::Document.new(title: "Sleep", text: "They slept.", address: "https://example.org/1", date: Date.new(2026, 1, 2), facets: { "journal" => "Cell" },
                                   people: [ Htmseek::Person.new(name: "Ann Lee", places: [ "Oslo" ]) ])
    one    = Document.receive(source, "1", given).refresh

    assert_equal [ "Sleep", "https://example.org/1", Date.new(2026, 1, 2), "Cell", "waiting" ], [ one.title, one.address, one.date, one.facets["journal"], one.state ]
    assert_equal [ { "name" => "Ann Lee", "places" => [ "Oslo" ] } ], one.people.map { it.slice("name", "places") }
    assert_equal [ [ 1, "They slept.", false ] ], one.versions.map { [ it.number, it.text, it.current? ] }
    assert_empty one.node_ids
  end

  test "a facet that is not of its type is not stored, and the document says so" do
    source = make_source
    given  = Htmseek::Document.new(title: "Sleep", text: "They slept.", facets: { "journal" => "Cell", "doi" => { "no" => 1 } })
    one    = Document.receive(source, "1", given).refresh

    assert_equal({ "journal" => "Cell" }, one.facets.to_h)
    assert_match(/DOI was left out/, one.facet_notes.join)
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
    assert_equal "https://pubmed.ncbi.nlm.nih.gov/12/", Document.new(address: "https://pubmed.ncbi.nlm.nih.gov/12/").web_address
    assert_equal %w[# # #], [ "javascript:alert(1)", "x\nhttps://example.org", nil ].map { Document.new(address: it).web_address }
  end
end
