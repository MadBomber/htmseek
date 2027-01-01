# frozen_string_literal: true

require_relative "test_helper"
require_relative "../support/narrowing"

class HtmseekMentionsTest < Minitest::Test
  def split(text, names) = Htmseek::Mentions.split(text, names)

  def test_names_are_cut_out_of_the_text
    assert_equal [ [ "Cytarabine treats " ], [ "Leukemia", 1 ], [ "." ] ], split("Cytarabine treats Leukemia.", { "leukemia" => 1 })
    assert_equal [ [ "Nothing here" ] ], split("Nothing here", { "leukemia" => 1 })
    assert_equal [ [ "Nothing here" ] ], split("Nothing here", {})
  end

  def test_the_longest_name_wins
    names = { "leukemia" => 1, "acute myeloid leukemia" => 2 }

    assert_equal [ [ "acute myeloid leukemia", 2 ], [ " and " ], [ "leukemia", 1 ] ], split("acute myeloid leukemia and leukemia", names)
  end

  def test_an_abbreviation_keeps_its_case_and_a_name_is_a_whole_word
    names = { "AS" => 1, "brain" => 2 }

    assert_equal [ [ "as " ], [ "AS", 1 ], [ " in brains" ] ], split("as AS in brains", names)
  end

  def test_an_abbreviation_after_a_hyphen_is_part_of_another_name
    assert_equal [ [ "Chef-ID and " ], [ "ID", 1 ] ], split("Chef-ID and ID", { "ID" => 1 })
  end

  def test_names_are_not_patterns_and_the_text_stays_whole
    text = "IL-6 (gp130+) rose. IL-6!"
    pieces = split(text, { "(gp130+)" => 1, "IL-6" => 2, "" => 3 })

    assert_equal text, pieces.map(&:first).join
    assert_equal [ 2, 1, 2 ], pieces.filter_map(&:last).grep(Integer)
  end

  def test_the_first_of_two_entities_with_one_name_counts
    assert_equal [ [ "GH", 5 ] ], split("GH", [ [ "GH", 5 ] ].to_h.merge("gh" => 6))
  end
end

# The parts that need no database
class HtmseekReaderTest < Minitest::Test
  # Stands in for the database
  Facts = Data.define(:known) do
    def initialize(known: {}) = super
    def terms(paths, _vocabulary = nil) = known.slice(*paths)
  end

  def tree(**around) = Htmseek::Reader::Tree.new({ path: [], children: [], siblings: [], **around }, Facts.new(known: { "diseases:down-syndrome" => { label: "Down Syndrome", code: "D004314", synonyms: [], elsewhere: [] } }))
  def tag(name) = Htmseek::Dataset::Tag.new(id: 3, name:, vocabulary: "mesh", article_ids: [])

  def test_a_tags_place_in_the_tree
    place = tree(path: [ { id: nil, name: "diseases", articles: 2, total: nil }, { id: 3, name: "diseases:down-syndrome", articles: 2, total: nil } ],
                 siblings: [ { id: 1, name: "diseases:neoplasms:blood-cancer", articles: 1, total: 1 } ]).place(tag("diseases:down-syndrome"))

    assert_equal [ { label: "diseases", id: nil, articles: 2 }, { label: "Down Syndrome", id: 3, articles: 2 } ], place[:path]
    assert_equal [ { id: 1, name: "blood cancer", via: [ "neoplasms" ], articles: 1 } ], place[:siblings]
    assert_equal({ code: "D004314", synonyms: [], elsewhere: [] }, place[:term])
    refute place.key?(:siblings_total)
  end

  def test_of_a_list_that_was_cut_it_is_said_how_long_it_is
    place = tree(children: [ { id: 1, name: "diseases:flu", articles: 1, total: 7 } ]).place(tag("diseases"))

    assert_equal [ 7, [], nil ], place.values_at(:children_total, :siblings, :siblings_total)
  end
end

# The endpoints, on rows made here
class HtmseekReaderRouteTest < Minitest::Test
  include HtmseekRequests

  def setup
    shelve(HtmseekTestRows.dataset)
  end

  def teardown = forget_shelves

  def test_something_that_is_not_there
    %w[/api/articles/999 /api/tags/x /api/entities/-1 /api/topics/0].each do |path|
      get at(path)

      assert_equal 404, last_response.status, path
      assert JSON.parse(last_response.body)["error"]
    end
  end
end

# What is read of one thing, on two shelves of books. Nothing here asks a model
class ReaderOfShelvesTest < ActiveSupport::TestCase
  include Narrowing

  setup do
    fill_shelves
    fill_attic
  end

  def reader = Htmseek::Reader.new(@shelf)
  def read_one(kind, id) = @shelf.within { reader.public_send(kind, id) }
  def number_of(name) = @shelf.within { HTM::Models::Entity.first(name:).id }
  def tag_of(path) = HTM.db[:tags].where(namespace: @shelf.namespace, name: path).get(:id)

  # A sentence that was taken from a book
  def say(key, text, **names)
    @shelf.within do
      id = HTM.db[:nodes].returning(:id).insert(content: text, token_count: 5, content_hash: SecureRandom.hex, namespace: @shelf.namespace).first[:id]
      HTM.db[:node_links].insert(from_node_id: id, to_node_id: named(key).node_id, kind: "derived_from")
      mention(id, names.transform_keys(&:to_s))
      id
    end
  end

  def alike(one, other, weight, **) = HTM.db[:node_relationships].insert(source_id: one, target_id: other, weight:, **)

  test "nothing reads the whole collection" do
    ferns = named(:ferns).id
    Htmseek::Dataset.stub(:for, ->(*) { flunk "It reads all of it." }) do
      assert_equal "Ferns", read_one(:article, ferns)[:name]
      assert_equal "fern", read_one(:entity, number_of("fern"))[:name]
      assert_equal "North bed", read_one(:tag, tag_of("beds:north"))[:name]
    end
  end

  test "a document comes with what belongs to it" do
    article = read_one(:article, named(:ferns).id)

    assert_equal "1998-04-01", article[:date]
    assert_equal [ %w[fern plant], %w[slug pest] ], article[:entities].map { it.values_at(:name, :type) }.sort
    assert_includes article[:text].map(&:first), "slug"
    assert_equal [ [ "North bed", 4 ] ], article[:tags].map { it.values_at(:name, :articles) }, "with those below it, as a search counts"
    assert_not_includes article[:facets].pluck(:key), "source"
  end

  test "a document says what it leads to and what leads to it, each with the kind of the link" do
    lead(:lilies, mosses: "embed", roses: nil)
    lilies, mosses = %i[lilies mosses].map { read_one(:article, named(it).id) }

    assert_equal [ %w[Mosses embed], [ "Roses", nil ] ], lilies[:links_to].map { it.values_at(:title, :kind) }
    assert_equal [ [ named(:lilies).id, "Lilies", "embed" ] ], mosses[:linked_from].map { it.values_at(:id, :title, :kind) }
    assert_equal [ { links_to: 2, linked_from: 0 }, { links_to: 0, linked_from: 1 } ], [ lilies, mosses ].pluck(:link_counts)
    assert_equal [ [], [] ], read_one(:article, named(:ferns).id).values_at(:links_to, :linked_from)
  end

  test "of very many links the first are listed and all are counted" do
    lead(:lilies, mosses: "embed", roses: nil, ferns: "link")
    said = @shelf.within { reader.send(:links_of, named(:lilies).id, most: 2) }

    assert_equal [ 2, { links_to: 3, linked_from: 0 } ], [ said[:links_to].size, said[:link_counts] ]
    assert_equal({ links_to: [], linked_from: [], link_counts: { links_to: 0, linked_from: 0 } }, reader.send(:links_of, 0))
  end

  test "a document says how its text is written, as the kind of its source does" do
    id = named(:ferns).id

    assert_equal "plain", read_one(:article, id)[:format]
    Htmseek::Markdown.stub(:written?, ->(kind) { kind == "shelf" }) { assert_equal "markdown", read_one(:article, id)[:format] }
  end

  test "a sentence of a document names more of it" do
    id = say(:ferns, "Ferns rot in loam.", loam: "soil")

    assert_equal [ [ "Ferns rot in " ], [ "loam", number_of("loam") ], [ "." ] ], read_one(:article, named(:ferns).id)[:propositions].sole[:text]
    assert_equal [ 1, 1 ], read_one(:proposition, id)[:place].values_at(:at, :of)
    assert_equal "Ferns", read_one(:proposition, id)[:article][:name]
    assert_nil read_one(:proposition, named(:ferns).node_id), "a text is not a sentence"
  end

  test "documents are alike in their text and in the names they share" do
    BOOKS.each_key { mean(it, 9 => 1.0) }
    { ferns: 1.0, clover: 0.9, thyme: 0.5 }.each { |key, near| mean(key, 1 => near, 2 => Math.sqrt(1 - (near**2))) }
    similar = read_one(:article, named(:ferns).id)[:similar]
    found   = similar.to_h { [ it[:name], it ] }

    assert_equal %w[slug], found["Hostas"][:shared].pluck(:name)
    assert_in_delta 0.9, found["Clover"][:text]
    assert_equal 6, similar.size
    assert_not_includes similar.pluck(:id), named(:ferns).id
  end

  test "sentences are alike by HTM's links in either direction, and only sentences" do
    one, two, three = %w[one two three].map { say(:ferns, "It is #{it}.") }
    alike(two, one, 0.9)
    alike(one, three, 0.95)
    alike(one, named(:mint).node_id, 0.99)

    assert_equal [ [ three, 0.95 ], [ two, 0.9 ] ], read_one(:proposition, one)[:similar].map { it.values_at(:id, :weight) }
  end

  test "a name says how many documents a search for it finds, and which" do
    slug = read_one(:entity, number_of("slug"))

    assert_equal [ "name.pest.slug", 2 ], slug.values_at(:filter, :total)
    assert_equal result("f=name.pest.slug").ids, slug[:articles].pluck(:id)
    assert_equal [ [ 1998, 1 ], [ 1999, 0 ], [ 2005, 0 ] ], slug[:years].values_at(0, 1, -1)
  end

  test "a name has the sentences that name it, and what is named beside it" do
    say(:ferns, "A slug eats a fern.", slug: "pest", fern: "plant")
    say(:hostas, "A slug hides in loam.", slug: "pest", loam: "soil")
    slug = read_one(:entity, number_of("slug"))

    assert_equal [ 2, [ "A slug eats a fern.", "A slug hides in loam." ] ], [ slug[:sentences], slug[:propositions].pluck(:text) ]
    assert_equal({ "plant" => %w[fern], "soil" => %w[loam] }, slug[:goes_with].to_h { [ it[:type], it[:top].pluck(:name) ] })
  end

  test "of a name in very many sentences all are counted, though not all are read" do
    3.times { |number| say(:ferns, "Slug #{number} eats a fern.", slug: "pest", fern: "plant") }
    slug = stub_const(Htmseek::Reader::Lookup, :SENTENCES, 2) { read_one(:entity, number_of("slug")) }

    assert_equal [ 3, 2, 2 ], [ slug[:sentences], slug[:sentences_read], slug[:goes_with].sum { it[:sentences] } ]
  end

  test "what was merged into another name gives that one, with both ways to write it" do
    id = number_of("slug")
    @shelf.within do
      other = HTM::Models::Entity.create(name: "slugs", entity_type: "pest")
      HTM.db[:entity_aliases].insert(entity_id: id, alias: "garden slug")
      HTM.db[:entity_aliases].insert(entity_id: other.id, alias: "field slug")
      other.update(merged_into_id: id)
      @merged = other.id
    end

    assert_equal [ id, [ "garden slug", "field slug" ] ], read_one(:entity, @merged).values_at(:id, :aliases)
  end

  test "a term has its place, and counts what is below it" do
    north = read_one(:tag, tag_of("beds:north"))

    assert_equal [ "term..beds:north", 4 ], north.values_at(:filter, :total)
    assert_equal [ [ "beds", 7 ], [ "North bed", 4 ] ], north[:path].map { it.values_at(:label, :articles) }
    assert_equal [ [ "east", 2 ] ], north[:children].map { it.values_at(:name, :articles) }
    assert_equal [ [ "south", 3 ] ], north[:siblings].map { it.values_at(:name, :articles) }
    assert_equal "N", north[:term][:code]
  end

  test "nothing of another collection is there, nor what is not there" do
    fern = @attic.within { HTM.db[:entities].returning(:id).insert(name: "zinnia", entity_type: "plant", namespace: @attic.namespace).first[:id] }
    attic = Document.first(collection_id: @attic.id)
    beds  = HTM.db[:tags].where(namespace: @attic.namespace).get(:id)

    { article: attic.id, entity: fern, tag: beds, proposition: attic.node_id }.each do |kind, id|
      assert_nil read_one(kind, id), kind
      assert_nil read_one(kind, 0), kind
    end
  end

  test "what was forgotten is in no list" do
    Htmseek::Memory::Store.new(@shelf).forget(named(:hostas), by: "me@example.org")
    gone = named(:hostas).id

    assert_nil read_one(:article, gone)
    assert_equal [ 1, [ "Ferns" ] ], read_one(:entity, number_of("slug")).then { [ it[:total], it[:articles].pluck(:name) ] }
    assert_equal 3, read_one(:tag, tag_of("beds:north"))[:total]
    assert_not_includes read_one(:article, named(:ferns).id)[:similar].pluck(:id), gone

    @shelf.within { mention(named(:mint).node_id, "peppermint" => "plant") }
    assert_equal "peppermint", read_one(:entity, number_of("peppermint"))[:name]
    Htmseek::Memory::Store.new(@shelf).forget(named(:mint), by: "me@example.org")
    assert_nil read_one(:entity, number_of("peppermint")), "only a forgotten document names it"
  end

  test "a term that only a forgotten document has is not there, nor below or beside another" do
    @shelf.within { HTM::Models::NodeTag.link_names(node_id: named(:mint).node_id, names: %w[beds:north:shed beds:cellar]) }
    shown = -> { read_one(:tag, tag_of("beds:north")).then { [ it[:children], it[:siblings] ].map { |tags| tags.pluck(:name) } } }
    assert_equal [ %w[east shed], %w[cellar south] ], shown.call.map(&:sort)
    assert_equal 1, read_one(:tag, tag_of("beds:cellar"))[:total]

    Htmseek::Memory::Store.new(@shelf).forget(named(:mint), by: "me@example.org")
    assert_equal [ %w[east], %w[south] ], shown.call
    %w[beds:north:shed beds:cellar].each { assert_nil read_one(:tag, tag_of(it)), it }
  end

  def around(path, most: 10) = @shelf.within { Htmseek::Reader::Lookup.around(path, most:) }
  # A memory has the lowest of the tags it is given at once, so one above another is given by itself
  def file(**names) = @shelf.within { names.each { |key, own| HTM::Models::NodeTag.link_names(node_id: named(key).node_id, names: own) } }

  test "near a tag are the nearest that are there, each with the documents that have it or one below it" do
    file(mint: %w[sheds:a:b])
    file(mint: %w[sheds:a:b:c sheds:a-b], ferns: %w[sheds:a:b:c:d sheds:z:y:x], roses: %w[sheds:a:b:c sheds:z:y:x], lilies: %w[sheds:z:y:x])
    found = around("sheds:a:b")
    told  = ->(list) { found[list].map { it.values_at(:name, :articles, :total) } }
    assert_equal [ [ "sheds", 4, nil ], [ "sheds:a", 3, nil ], [ "sheds:a:b", 3, nil ] ], told[:path]
    assert_equal [ nil, nil, tag_of("sheds:a:b") ], found[:path].pluck(:id), "no tag is there for the first two"
    assert_equal [ [ "sheds:a:b:c", 3, 1 ] ], told[:children], "what is below another of them is not listed, but counted"
    assert_empty told[:siblings], "sheds:a-b is not below sheds:a"
    assert_equal [ [ "sheds:z:y:x", 3, 3 ], [ "sheds:a-b", 1, 3 ], [ "sheds:a:b", 3, 3 ] ], around("sheds")[:children].map { it.values_at(:name, :articles, :total) }, "those that most documents have themselves come first"
    assert_empty around("sheds")[:siblings], "nothing is beside the first level"
  end

  test "of the tags near one as many are read as are listed, and it is said how many there are" do
    file(mint: %w[sheds:c sheds:b sheds:a], ferns: %w[sheds:c])
    assert_equal [ [ "sheds:c", 2 ], [ "sheds:a", 2 ] ], around("sheds:b", most: 2)[:siblings].map { it.values_at(:name, :total) }
  end

  test "a tag without documents is listed when one below it has some, and not without" do
    file(mint: %w[sheds:a])
    file(mint: %w[sheds:a:b sheds:c])
    HTM.db[:node_tags].where(tag_id: %w[sheds:a sheds:c].map { tag_of(it) }).delete
    assert_equal [ [ "sheds:a", 1 ] ], around("sheds")[:children].map { it.values_at(:name, :articles) }
  end

  # ── the palette ──

  def called(text) = @shelf.within { Htmseek::Reader::Finder.new(text, titles: { "beds" => "Beds" }).to_a.map { it.values_at(:kind, :name, :note) } }

  test "a name or a term that no document holds is not offered, as its page would not be there" do
    @shelf.within do
      htm  = HTM.new(robot_name: "HTM CLI")
      note = without_models { HTM::Models::Node[htm.remember("Zinnia grows by the zinc pail.", tags: [ "zinc:pail" ])] }
      HTM::EntityResolver.link_mentions(note, [ { canonical_name: "Zinnia", type: "plant", text: "Zinnia", role: nil, confidence: nil } ])
    end
    zinnia = HTM.db[:entities].where(name: "Zinnia", namespace: @shelf.namespace).get(:id)

    assert_kind_of Integer, zinnia
    assert_nil read_one(:entity, zinnia)
    assert_empty called("zin")
  end

  test "documents, names and terms are found by a part of what they are called" do
    assert_equal [ %w[entity fern plant], %w[article Ferns 1998] ], called("FER")
    assert_equal [ [ "tag", "North bed", "Beds, in beds" ] ], called("bed nor")
    assert_equal [ %w[article Ferns 1998] ], called("ferns")
    named(:ferns).update(key: "X-17")
    assert_equal [ %w[article Ferns 1998] ], called("x-17"), "by what its source calls it"
    assert_empty called("x-1")
    assert_empty called("zinnia")
  end

  test "signs of a pattern are only signs, and nothing finds nothing" do
    [ "%", "_", "\\", "", " ", "\u0000", "f%n" ].each { assert_empty called(it), it.inspect }
  end

  test "an alias finds the name" do
    HTM.db[:entity_aliases].insert(entity_id: number_of("slug"), alias: "gastropod")
    assert_equal [ %w[entity slug pest] ], called("gastro")
  end

  # ── what no search finds ──

  test "how many of a source are not in the memory yet, or never will be" do
    make_document("late", source: @main)
    make_document("bad", source: @main, now: :failed)
    make_document("gone", source: @main).update(forgotten_at: Time.current)

    assert_equal({ listed: 11, failed: 1, waiting: 1, twins: 0 }, Htmseek::Reader::Unfound.new(@shelf, @main.id).to_h)
    assert_nil Htmseek::Reader::Unfound.new(@attic, @main.id).to_h
  end
end
