require "test_helper"
require "support/shelves"
require "support/many_documents"
require "support/statements"
require Rails.root.join("db/htmseek/00120_create_htmseek_links.rb").to_s

class LinkTest < ActiveSupport::TestCase
  include Shelves
  include Statements

  setup { @source = attach_shelf }

  # Puts a book on the shelf that leads to others
  #
  # @param to [Hash{Symbol => String, nil}] key => kind
  def shelve(key, where: "main", **to)
    links = to.map { |other, kind| Htmseek::Link.new(to: other.to_s, kind:) }
    Htmseek::Shelf.items(where)[key.to_s] = { title: key.to_s.capitalize, text: "All about #{key} on #{where}.", links: }
  end

  def to(key, source = @source)   = book(key.to_s, source).links_to.map { [ it.title, it.kind ] }
  def from(key, source = @source) = book(key.to_s, source).linked_from.map { [ it.title, it.kind ] }
  def store = Htmseek::Memory::Store.new(@collection)

  test "a link is seen from both ends, with its kind, in the order of the document" do
    shelve(:ferns, roses: "link", mosses: "embed", ivies: nil)
    %i[roses mosses ivies].each { shelve(it) }
    shelve(:ivies, roses: "link")
    read

    assert_equal [ %w[Roses link], %w[Mosses embed], [ "Ivies", nil ] ], to(:ferns)
    assert_equal [ %w[Ferns link], %w[Ivies link] ], from(:roses)
    assert_equal [ book("roses").id ], book("ivies").links_to.map(&:id)
    assert_equal [ [], [] ], [ to(:mosses), from(:ferns) ]
  end

  test "a link and an embed of the same document are two, the same link twice is one, and none leads to itself" do
    shelve(:roses)
    shelve(:ferns).update(links: [ %w[roses link], %w[roses embed], %w[roses link], %w[ferns link], [ "", nil ], [ "x" * 3_000, "link" ] ].map { |key, kind| Htmseek::Link.new(to: key, kind:) })
    read
    assert_equal [ %w[Roses link], %w[Roses embed] ], to(:ferns)
    assert_equal 2, Link.where(document_id: book("ferns").id).count
  end

  test "a document that comes with a later reading is found then" do
    shelve(:ferns, roses: "link")
    read
    assert_empty to(:ferns)

    shelve(:roses)
    read
    assert_equal [ [ %w[Roses link] ], [ %w[Ferns link] ] ], [ to(:ferns), from(:roses) ]
  end

  test "the old links of a changed document go, also when its text is the same" do
    %i[roses mosses].each { shelve(it) }
    shelve(:ferns, roses: "link")
    read
    shelve(:ferns, mosses: "embed")
    read
    assert_equal [ [ %w[Mosses embed] ], [] ], [ to(:ferns), from(:roses) ]

    shelve(:ferns)
    read
    assert_equal [ [], 0 ], [ to(:ferns), Link.where(document_id: book("ferns").id).count ]
  end

  test "what an enricher adds leaves the links, and writes none again" do
    shelve(:roses)
    shelve(:ferns, roses: "link")
    read
    before = Link.select_map(:id)
    book("ferns").fill
    assert_equal [ [ %w[Roses link] ], before ], [ to(:ferns), Link.select_map(:id) ]
  end

  test "where keys are a source's own, the same key in another source is another document" do
    other = attach_shelf(where: "other")
    shelve(:ferns, roses: "link")
    shelve(:roses, where: "other")
    [ @source, other ].each { |source| read(source) }
    both = @collection.documents_dataset
    assert_equal [ [], [], [] ], [ to(:ferns), from(:roses, other), Link.among(both.select_map(:id)).links ]

    both.update(scope_source_id: nil)
    assert_equal [ [ %w[Roses link] ], [ %w[Ferns link] ] ], [ to(:ferns), from(:roses, other) ], "where keys are the collection's, it is that one"
  end

  test "another collection's documents, and another kind's, are no end" do
    shelve(:ferns, roses: "link")
    read
    attic = attach_shelf(collection: make_collection("Attic"), where: "attic")
    shelve(:roses, where: "attic")
    read(attic)
    make_document("roses", now: :stored, source: nil)
    assert_empty to(:ferns)
  end

  test "a document that was forgotten or waits is no end, and is one again when it is back" do
    shelve(:roses)
    shelve(:ferns, roses: "link")
    read
    store.forget(book("roses"), by: "me@example.org")
    assert_equal [ [], [] ], [ to(:ferns), from(:roses) ]

    without_models { store.restore(book("roses")) }
    import
    assert_equal [ [ %w[Roses link] ], [ %w[Ferns link] ] ], [ to(:ferns), from(:roses) ]

    store.forget(book("ferns"), by: "me@example.org")
    assert_equal [ [], [] ], [ to(:ferns), from(:roses) ]

    shelve(:mosses, roses: "link")
    reading = @source.add_reading({})
    reading.take(@source.reader.list)
    assert_equal [ [], [] ], [ to(:mosses), from(:roses) ], "it waits"
    import
    assert_equal [ %w[Mosses link] ], from(:roses)
  end

  test "a document that is removed takes its links with it, and is found again when it comes back" do
    shelve(:roses)
    shelve(:ferns, roses: "link")
    read
    store.discard(Document.where(id: book("roses").id))
    assert_equal [ [], 1 ], [ to(:ferns), Link.count ]

    read
    assert_equal [ %w[Roses link] ], to(:ferns)
    store.discard(Document.where(id: book("ferns").id))
    assert_equal [ [], 0 ], [ from(:roses), Link.count ]
  end

  test "the links among some documents" do
    shelve(:ferns, roses: "link", mosses: "embed")
    shelve(:roses, ferns: "link")
    shelve(:mosses)
    read
    ferns, roses, mosses = %w[ferns roses mosses].map { book(it).id }
    assert_equal [ [ ferns, roses, "link" ], [ roses, ferns, "link" ] ], Link.among([ ferns, roses ]).links.map(&:deconstruct)
    assert_equal [ 3, 0 ], Link.among([ ferns, roses, mosses ]).then { [ it.links.size, it.left_out ] }
    assert_equal [ [], 0 ], Link.among([]).deconstruct
    assert_equal [ [ [ ferns, roses, "link" ] ], 2 ], Link.among([ ferns, roses, mosses ], limit: 1).then { [ it.links.map(&:deconstruct), it.left_out ] }
    assert_equal [ 3, 0 ], Link.among([ ferns, roses, mosses ], limit: 3).then { [ it.links.size, it.left_out ] }
  end

  test "of many links some are read, and it is said how many there are" do
    shelve(:roses)
    shelve(:ferns, roses: "link", mosses: "link")
    shelve(:mosses, roses: "link")
    read
    assert_equal [ 1, { links_to: 0, linked_from: 2 } ], [ book("roses").linked_from(limit: 1).size, book("roses").link_counts ]
    assert_equal [ 1, { links_to: 2, linked_from: 0 } ], [ book("ferns").links_to(limit: 1).size, book("ferns").link_counts ]
  end

  test "a kind is as long as its place" do
    shelve(:roses)
    shelve(:ferns).update(links: %w[a b].map { Htmseek::Link.new(to: "roses", kind: "k" * 5_000 + it) })
    read
    assert_equal [ [ "Roses", "k" * 50 ] ], to(:ferns)
  end

  test "the links that documents had before there was a table are filled in" do
    shelve(:ferns, roses: "link", mosses: "embed")
    shelve(:roses)
    read
    own = [ { "to" => "ferns" }, { "to" => "roses", "kind" => "link" }, { "to" => "roses", "kind" => "link" }, { "to" => "mosses" }, { "to" => "roses", "kind" => "k" * 60 }, { "to" => "" }, { "to" => "y" * 3_000 } ]
    Document.where(id: book("ferns").id).update(details: Sequel.pg_jsonb({ "links" => own }))
    Document.where(id: book("roses").id).update(details: Sequel.pg_jsonb({ "links" => "none" }))
    Link.dataset.delete
    filled = statements_of { CreateHtmseekLinks.new(HTM.db).fill(1) }.grep(/INSERT INTO htmseek_links/).size
    assert_equal [ [ "roses", "link" ], [ "mosses", nil ], [ "roses", "k" * 50 ] ], Link.order(:id).select_map(%i[to_key kind])
    assert_equal Document.count, filled, "a statement for each part of the documents, however far apart their numbers are"

    before = Link.order(:id).select_map(:id)
    Link.note(book("ferns"))
    assert_equal before, Link.order(:id).select_map(:id), "both ways to write them come to the same"
  end

  test "a hundred thousand links are read by an index, one statement for each end" do
    ManyDocuments.make(@collection, documents: 5_000)
    HTM.db.run(<<~SQL)
      INSERT INTO htmseek_links (document_id, to_key, kind) SELECT id, 'many-' || 1 + (substring(key FROM 6)::int * 7 + step * 13) % 5000, 'link'
      FROM htmseek_documents, generate_series(1, 20) step WHERE key LIKE 'many-%'
    SQL
    HTM.db.run("ANALYZE htmseek_links, htmseek_documents, htmseek_versions")
    assert_equal 100_000, Link.count

    one = book("many-4321")
    # The first to ask for links in a process also asks what the table is made of, which is no statement of these
    queries = { links_to: nil, linked_from: nil }.to_h { |way, _| [ way, statements_of { assert_equal 20, one.public_send(way).size }.grep(/htmseek_links/) ] }
    queries.each do |way, asked|
      assert_equal 1, asked.size, way
      plan = HTM.db.fetch("EXPLAIN #{asked.first[/SELECT.*/m]}").map { it[:"QUERY PLAN"] }.join("\n")
      # Of the links: a small table beside them may be read whole
      assert_no_match(/Seq Scan on htmseek_links/, plan, way)
      assert_match(/htmseek_links_(once|to_key)/, plan, way)
    end
  end
end
