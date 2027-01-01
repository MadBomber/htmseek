require "test_helper"
require "support/free_tags"
require "support/statements"

# Tags as somebody wrote them into the documents, from the shelf to the search
class FreeTagsTest < ActiveSupport::TestCase
  include FreeTagging
  include Statements

  test "documents with a tag and with one above it are both found below that" do
    tag_book(:deep, "a/b")
    tag_book(:high, "A")
    tag_book(:other, "c")
    read

    assert_equal [ %w[own:labels:a:b], %w[own:labels:a] ], [ tags_of(:deep), tags_of(:high) ]
    assert_equal [ %w[deep high], %w[deep], %w[deep high other] ], %w[own:labels:a own:labels:a:b own:labels].map { filed_below(it) }
  end

  test "what a path cannot say has a mark, so that two tags are never one, and what is written there is shown" do
    tag_book(:mixed, "Projekt/Größe", "plan/日本", "Задача-2026", "Отпуск-2026", "c++", "c#")
    read

    assert_equal 6, tags_of(:mixed).size
    marked = %w[own:labels:2026-u9456162d9d own:labels:plan:ucf2abf0c5b own:labels:projekt:grosse]
    assert_equal marked, tags_of(:mixed) & marked
    assert_empty book("mixed").facet_notes
    assert_equal %w[c# c++ plan Projekt Задача-2026 Отпуск-2026].sort, counts.all_of("term.labels.").values.map(&:text).sort
    assert_equal %w[日本], counts.all_of("term..own:labels:plan").values.map(&:text)
    assert_equal %w[Größe], counts.all_of("term..own:labels:projekt", like: "GRÖ").values.map(&:text)
  end

  test "the drawer and the palette show a tag as it is written, and whose it is" do
    tag_book(:one, "Projekt/Größe", "Projekt/日本")
    tag_book(:two, "projekt")
    read
    @collection.refresh.within do
      size = HTM.db[:tags].where(namespace: @collection.namespace, name: "own:labels:projekt:grosse").get(:id)
      drawn = Htmseek::Reader.new(@collection).tag(size)
      assert_equal [ "Größe", "labels", nil, 1 ], drawn.values_at(:name, :vocabulary, :term, :total)
      assert_equal %w[own labels projekt Größe], drawn[:path].pluck(:label)
      assert_equal [ %w[日本], [] ], [ drawn[:siblings].pluck(:name), drawn[:children] ]

      find = ->(text) { Htmseek::Reader::Finder.new(text, titles: { "labels" => "Labels" }).to_a.select { it[:kind] == "tag" }.map { it.values_at(:id, :name, :note) } }
      assert_equal [ [ [ size, "Größe", "Labels, in Projekt" ] ] ] * 2, [ find["größe"], find["grosse"] ]
      assert_equal %w[日本], find["日本"].map { it[1] }
    end
  end

  test "a hit and the graph show the tags of the documents as they are written, and each narrows by its tag" do
    tag_book(:one, "Projekt/Größe", "c++")
    tag_book(:two, "Projekt/Größe")
    read
    set  = Htmseek::ResultSet.new(Htmseek::Query.new, @collection.refresh)
    size = "term..own:labels:projekt:grosse"
    hits = set.hits.to_h { |hit| [ hit.title, hit.marks.map { it.to_h.values_at(:text, :of, :filter) } ] }
    assert_equal [ [ "Größe", "labels", size ], [ "c++", "labels", "term..own:labels:#{Htmseek::TagPath.fold("c++")}" ] ], hits["One"]
    assert_equal [ [ "Größe", "labels", size ] ], hits["Two"]

    shared = Htmseek::Drawing.new(set).to_h[:shared].sole
    assert_equal [ :term, "labels", "Labels", "tag", "Größe", size ], shared.values_at(:kind, :group, :label, :token, :text, :filter)
    assert_equal %w[one two].map { book(it).id }.sort, shared[:documents].sort
    assert_equal 2, Htmseek::ResultSet.new(Htmseek::Query.read("f=#{size.gsub(":", "%3A")}"), @collection).total
  end

  test "a long tag is cut, and that is noted" do
    tag_book(:long, "x" * 5_000, "#{"x" * 5_000}y", "a/" * 30 + "b", " / ")
    read
    assert_equal [ 3, true ], [ tags_of(:long).size, tags_of(:long).all? { it.size < 500 } ]
    notes = book("long").facet_notes
    assert_equal 4, notes.size
    assert_equal 1, notes.grep(/left out: nothing is written there/).size
    assert_equal 3, notes.grep(/is long. It is filed as "/).size
    assert_equal 3, counts.all_of("term.labels.").values.size, "each can be chosen"
  end

  test "with another prefix, or without the vocabulary, a document loses the tags it was given" do
    tag_book(:one, "a")
    read
    node  = book("one").node_id
    write = -> { @collection.within { Htmseek::Memory::Store.new(@collection).annotate([ book("one").id ]) } }
    Htmseek::FreeTags.stub(:vocabularies, [ FreeTagging::LABELS.with(prefix: "own:marks") ]) { write.call }
    assert_equal %w[own:marks:a], tags_on(node)
    write.call
    assert_equal %w[own:labels:a], tags_on(node)
    Htmseek::FreeTags.stub(:vocabularies, []) { write.call }
    assert_empty tags_on(node)
  end

  test "a term of a list that a document has no more goes from its propositions too, and nothing else is touched" do
    beds = { "B1" => "beds:north", "B2" => "beds:south" }
    beds.each { |code, path| HTM::Models::VocabularyTerm.create(vocabulary: "beds", external_id: code, label: path, path:, names: Sequel.pg_array([ path ], :text)) }
    terms = ->(*codes) { codes.map { Htmseek::Term.new(vocabulary: "beds", code: it, name: beds[it]) } }
    tag_book(:one).update(terms: terms["B1", "B2"])
    tag_book(:two).update(terms: terms["B1"])
    read
    one, two = %w[one two].map { book(it).node_id }
    stated   = [ one, two ].map { |node| @collection.within { proposition_of(node).tap { HTM::TagPropagation.to_propositions(node) } } }
    assert_equal [ beds.values, beds.values.first(1) ], stated.map { tags_on(it) }

    tag_book(:one).update(terms: terms["B2"])
    without_models { read }
    assert_equal [ %w[beds:south], %w[beds:south], %w[beds:north], %w[beds:north] ], [ one, stated.first, two, stated.last ].map { tags_on(it) }
  end

  # @return [Integer] how many statements, each of which may be several lines of the log
  def asked(&) = statements_of { @collection.within(&) }.grep(/\A[A-Z], \[/).size

  test "a document's tags are written again with as many statements however many they are and however long its text is" do
    tag_book(:one, "a", text: "Short.")
    tag_book(:two, *Array.new(12) { "tag #{it}" }, text: Array.new(40) { |at| "Part #{at} of it. #{"word#{at} " * 80}" }.join("\n\n"))
    read
    one, two = %w[one two].map { book(it) }
    pieces   = HTM.db[:htmseek_pieces].where(version_id: two.versions_dataset.select(:id)).select_map(:node_id)
    assert_operator pieces.size, :>, 5
    counted = [ one, one, two ].map { |document| asked { Htmseek::Memory::Annotation.new(document).send(:tag, []) } }
    assert_equal counted[1], counted[2], "the first time the collection is asked for its vocabularies as well"
    assert_operator counted[2], :<=, 12
    assert(pieces.all? { tags_on(it).size == 12 })
  end

  test "memories are given tags at once: those that are there, new ones, and ones that were taken away" do
    tag_book(:one, "a")
    tag_book(:two, "b")
    read
    nodes  = %w[one two].map { book(it).node_id }
    filing = Htmseek::Memory::Filing
    give   = ->(*names) { asked { filing.link(nodes, names) } }
    give.call("own:labels:a", "own:labels:new", "own:labels:new:deep")
    assert_equal [ %w[own:labels:a own:labels:new:deep], %w[own:labels:a own:labels:b own:labels:new:deep] ], nodes.map { tags_on(it) }

    made = HTM.db[:node_tags].where(node_id: nodes).select_order_map(%i[id created_at])
    HTM.db[:node_tags].where(node_id: nodes.first).update(deleted_at: Time.current)
    @collection.within { HTM::Models::Tag.first(name: "own:labels:new:deep").update(deleted_at: Time.current) }
    give.call("own:labels:a", "own:labels:new:deep")
    assert_equal %w[own:labels:a own:labels:new:deep], tags_on(nodes.first)
    assert_equal made, HTM.db[:node_tags].where(node_id: nodes).select_order_map(%i[id created_at]), "the same links, brought back"
    assert_equal 2, give.call("own:labels:a", "own:labels:new:deep"), "one for the tags, one for the links"
    assert_equal [ 0, 0 ], [ give.call, asked { filing.link([], %w[own:labels:a]) } ]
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
    assert_equal [ %w[own:labels:a] ] * 2, [ node, stated ].map { tags_on(it) }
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

  test "a proposition that is the text of a document keeps the tags of that document" do
    tag_book(:one, "a", "b")
    tag_book(:two, "b")
    read
    one, two = %w[one two].map { book(it).node_id }
    HTM.db[:nodes].where(id: two).update(epistemic_status: "extracted")
    HTM.db[:node_links].insert(from_node_id: two, to_node_id: one, kind: "derived_from", process: "proposition_job")

    tag_book(:one, "a")
    read
    assert_equal %w[own:labels:a], tags_on(one)
    assert_includes tags_on(two), "own:labels:b"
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
    gift = Htmseek::Enrichment.new(terms: label("x/y", "日本", "x" * 99))
    batch = Htmseek::Enriching::Batch.allocate
    @collection.within do
      assert_nil batch.send(:unknown, gift)
      assert_match(/xxx.* is long/, Htmseek::FreeTags.notes(gift.terms).sole)
    end
  end

  test "only an open vocabulary has such tags" do
    free = Htmseek::FreeTags
    terms = [ [ "beds", "a" ], [ nil, "a" ], [ "labels", "A" ], [ "labels", "a" ] ].map { |vocabulary, code| { "vocabulary" => vocabulary, "code" => code } }
    @collection.within do
      assert_equal [ free::Filed.new(path: "own:labels:a", names: %w[A]) ], free.filed(terms)
      assert_equal %w[a own], free.without(%w[a own:labels own:labels:x own])
      assert_equal [ "labels", "labels", nil, nil ], %w[own:labels own:labels:x own:labelsx own].map { free.owner(it)&.name }
      assert_equal [ true, true, true, false ], %w[own:labels own:labels:x own owns].map { free.touch?(it) }
    end
  end

  test "a collection cannot be set up when a list has its terms where the tags would be" do
    assert_empty Htmseek::FreeTags.taken
    HTM.db[:vocabulary_terms].insert(vocabulary: "titles", external_id: "T1", label: "Own", path: "own:house")
    refused = Collection.new(name: "New", domain: "general")
    refute_predicate refused, :valid?
    assert_equal [ 'The tags of Labels would begin with "own:labels", as terms of the list "titles" do. One of the two plugins has to be removed.' ], refused.errors.full_messages
    assert_predicate @collection.set(name: "Renamed"), :valid?
    second = Source.new(collection_id: @collection.id, kind: @source.kind, name: "Second", where: "other", every_hours: 24)
    refute_predicate second, :valid?
    assert_includes second.errors.full_messages, refused.errors.full_messages.first
  end

  test "the life of the memory tells the documents' tags from the model's" do
    tag_book(:one, "a", "b")
    read
    lanes = @collection.within do
      HTM::Models::NodeTag.link_names(node_id: book("one").node_id, names: %w[garden:plant])
      Htmseek::Health::Life.timeline("nobody")[:lanes].to_h { it.values_at(:kind, :total) }
    end
    assert_equal({ "tag" => 1, "given" => 2 }, lanes.slice("tag", "given", "filed"))
  end

  test "a path has its room below the prefix" do
    path = @collection.within { Htmseek::FreeTags.filed([ { "vocabulary" => "labels", "code" => [ *Array.new(6) { "#{"x" * 59}#{it}" }, "y" * 34 ].join("/") } ]).first.path }

    assert_operator path.size, :>, Htmseek::TagPath::LONGEST
    assert_operator path.delete_prefix("own:labels:").size, :<=, Htmseek::TagPath::LONGEST
    assert_equal 411, path.size
  end

  test "documents that were stored before their tags were tags get them at the sweep, and nothing is done twice" do
    tag_book(:old, "Shade", "c++")
    tag_book(:bare)
    read
    as_before(book("old"))
    assert_empty tags_of(:old)
    read
    assert_empty tags_of(:old), "it is as it was, so no reading writes its tags"

    SweepJob.perform_now

    assert_equal [ "own:labels:#{Htmseek::TagPath.fold("c++")}", "own:labels:shade" ], tags_of(:old)
    assert_equal %w[Shade c++], counts.all_of("term.labels.").values.map(&:text).sort
    assert_equal 0, Htmseek::Memory::Refiling.new(@collection).call
  end

  test "the tags follow a vocabulary that got another prefix, and go with one that is open no more" do
    tag_book(:old, "Shade")
    read
    @labels = ->(**) { [ FreeTagging::LABELS.with(prefix: "own:marks") ] }
    assert_equal 1, Htmseek::Memory::Refiling.new(@collection.refresh).call
    assert_equal %w[own:marks:shade], tags_of(:old)
    @labels = ->(**) { [] }
    assert_equal 1, Htmseek::Memory::Refiling.new(@collection.refresh).call
    assert_empty tags_of(:old)
    assert_empty HTM.db[:htmseek_filings].where(document_id: book("old").id).all
  end

  test "the pass writes ten documents at a change, in the order of their numbers" do
    12.times { tag_book("b#{it}", "Shade") }
    read
    Document.where(collection_id: @collection.id).each { as_before(it) }
    asked = []
    store = Object.new.tap { |fake| fake.define_singleton_method(:annotate) { asked << it } }

    assert_equal 12, Htmseek::Memory::Refiling.new(@collection, store:).call
    assert_equal [ 10, 2 ], asked.map(&:size)
    assert_equal asked.flatten.sort, asked.flatten
  end

  test "only a collection that has such a vocabulary keeps the models from its prefix" do
    other = make_collection("Without labels")
    @labels = ->(kinds:, **) { kinds.any? ? [ FreeTagging::LABELS ] : [] }
    @collection.refresh
    assert_equal [ [ "labels" ], [] ], [ @collection, other ].map { |one| one.within { Htmseek::FreeTags.vocabularies.map(&:name) } }
    assert_equal [ [], %w[own:labels:pdf] ], [ @collection, other ].map { |one| one.within { HTM::TagService.validate_and_filter_tags(%w[own:labels:pdf]) } }
    assert_nil other.within { Htmseek::FreeTags.owner("own:labels:pdf") }
    assert_empty Htmseek::FreeTags.vocabularies, "outside any collection"
    assert_equal [ "labels" ], HTM.with_namespace(@collection.namespace) { Htmseek::FreeTags.vocabularies.map(&:name) }, "as in a job of HTM, which knows the namespace only"
  end

  private
    def counts = Htmseek::ResultSet.new(Htmseek::Query.new, @collection.refresh).counts

    # Takes from a document what this batch gave it: as if it had been stored before
    def as_before(document)
      HTM.db[:htmseek_filings].where(document_id: document.id).delete
      free = HTM.db[:tags].where(namespace: @collection.namespace).where(Sequel.like(:name, "own:labels:%")).select(:id)
      HTM.db[:node_tags].where(node_id: document.node_ids, tag_id: free).delete
    end

    # @return [Integer] a statement taken from these memories
    def proposition_of(*nodes)
      id = HTM.db[:nodes].insert(content: "Something is so.", content_hash: SecureRandom.hex, namespace: @collection.namespace, epistemic_status: "extracted")
      nodes.each { HTM.db[:node_links].insert(from_node_id: id, to_node_id: it, kind: "derived_from", process: "proposition_job") }
      id
    end
end
