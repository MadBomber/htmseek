require "test_helper"
require "support/free_tags"

# Tags as somebody wrote them into the documents, from the shelf to the search
class FreeTagsTest < ActiveSupport::TestCase
  include FreeTagging

  test "documents with a tag and with one above it are both found below that" do
    tag_book(:deep, "a/b")
    tag_book(:high, "A")
    tag_book(:other, "c")
    read

    assert_equal [ %w[own:labels:a:b], %w[own:labels:a] ], [ tags_of(:deep), tags_of(:high) ]
    assert_equal [ %w[deep high], %w[deep], %w[deep high other] ], %w[own:labels:a own:labels:a:b own:labels].map { filed_below(it) }
  end

  test "what cannot be a tag is left out, and that is noted" do
    tag_book(:mixed, "日本", "🔥", "Projekt/Größe", "plan/日本")
    read

    assert_equal %w[own:labels:plan own:labels:projekt:grosse], tags_of(:mixed)
    notes = book("mixed").facet_notes
    assert_equal 3, notes.size
    assert_match(/"日本" was left out/, notes[0])
    assert_match(/"🔥" was left out/, notes[1])
    assert_match(%r{"plan/日本" is filed as "plan"}, notes[2])
    assert_equal %w[日本 🔥 Projekt/Größe plan/日本], book("mixed").terms.map { it["code"] }
  end

  test "a tag that the document has no more goes from the memory, and from the propositions that had it of that" do
    tag_book(:one, "a", "a/b", "c")
    read
    node   = book("one").node_id
    stated = @collection.within { proposition_of(node) }
    @collection.within { HTM::TagPropagation.to_propositions(node) }
    assert_equal [ %w[own:labels:a:b own:labels:c] ] * 2, [ node, stated ].map { tags_on(it) }

    tag_book(:one, "a")
    read
    assert_equal node, book("one").node_id
    assert_equal [ %w[own:labels:a], [] ], [ node, stated ].map { tags_on(it) }
    assert_equal %w[one], filed_below("own:labels:a")
    assert_empty filed_below("own:labels:c")
  end

  test "a proposition of two memories keeps a tag that the other one has" do
    tag_book(:one, "a", "b")
    tag_book(:two, "a")
    read
    nodes  = %w[one two].map { book(it).node_id }
    stated = @collection.within { proposition_of(*nodes) }
    @collection.within { nodes.each { HTM::TagPropagation.to_propositions(it) } }

    tag_book(:one)
    read
    assert_equal [ [], %w[own:labels:a], %w[own:labels:a] ], [ *nodes, stated ].map { tags_on(it) }
  end

  test "two documents with one memory, one with the tag and one without" do
    other = attach_shelf(where: "other")
    tag_book(:tagged, "a/b", text: "The same.").update(title: "Same")
    tag_book(:plain, text: "The same.", where: "other").update(title: "Same")
    [ @source, other ].each { read(it) }
    assert_equal tagged = book("tagged").node_id, book("plain", other).node_id
    assert_equal %w[own:labels:a:b], tags_on(tagged)

    tag_book(:plain, "a", text: "The same.", where: "other").update(title: "Same")
    read(other)
    assert_equal %w[own:labels:a own:labels:a:b], tags_on(tagged)

    tag_book(:tagged, text: "The same.").update(title: "Same")
    read
    assert_equal %w[own:labels:a], tags_on(tagged)

    tag_book(:plain, text: "The same.", where: "other").update(title: "Same")
    read(other)
    assert_empty tags_on(tagged)
  end

  test "forgotten and restored, a document has its tags again" do
    tag_book(:one, "a")
    read
    store = Htmseek::Memory::Store.new(@collection)
    store.forget(book("one"), by: "me@example.org")
    assert_empty filed_below("own:labels:a")
    without_models { store.restore(book("one")) }
    import
    assert_equal [ %w[own:labels:a], %w[one] ], [ tags_of(:one), filed_below("own:labels:a") ]
  end

  test "the views know the vocabulary of such a tag" do
    tag_book(:one, "a/b")
    read
    data = Htmseek::ResultSet.new(Htmseek::Query.new, @collection.refresh).dataset
    assert_equal [ [ "own:labels:a:b", "labels" ] ], data.tags.map { [ it.name, it.vocabulary ] }
  end

  test "an enricher's tags are filed too, and what cannot be is told" do
    gift = Htmseek::Enrichment.new(terms: label("x/y", "日本"))
    batch = Htmseek::Enriching::Batch.allocate
    assert_nil batch.send(:unknown, gift)
    assert_match(/日本/, Htmseek::FreeTags.notes(gift.terms).sole)
  end

  test "only an open vocabulary has such tags" do
    free = Htmseek::FreeTags
    assert_equal [ nil, nil, "own:labels:a" ], [ { "vocabulary" => "beds", "code" => "a" }, { "vocabulary" => nil, "code" => "a" }, { "vocabulary" => "labels", "code" => "A" } ].map { free.path(it) }
    assert_equal [ "labels", "labels", nil, nil ], %w[own:labels own:labels:x own:labelsx own].map { free.owner(it)&.name }
    assert_equal [ true, true, true, false ], %w[own:labels own:labels:x own owns].map { free.touch?(it) }
  end

  private
    # @return [Integer] a statement taken from these memories
    def proposition_of(*nodes)
      id = HTM.db[:nodes].insert(content: "Something is so.", content_hash: SecureRandom.hex, namespace: @collection.namespace, epistemic_status: "extracted")
      nodes.each { HTM.db[:node_links].insert(from_node_id: id, to_node_id: it, kind: "derived_from", process: "proposition_job") }
      id
    end
end
