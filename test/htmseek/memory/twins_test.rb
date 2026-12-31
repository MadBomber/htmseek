require "test_helper"
require "support/narrowing"
require "support/whole_lists"

# Two books with the same words are one memory. What is said of one must never stay with the other.
class TwinsTest < ActiveSupport::TestCase
  include Narrowing
  include WholeLists

  NOBODYS = %w[document_id piece kind source_ids dated room isbn].freeze

  setup do
    fill_shelves
    @other.update(own_settings: { when_deleted: "forget" })
    @main.update(own_settings: { when_deleted: "forget" })
  end

  def store = Htmseek::Memory::Store.new(@shelf)
  def listed(string) = total_and_listed(@shelf.refresh, string).last
  def bed(code) = [ Htmseek::Term.new(vocabulary: "beds", code:, name: BEDS[code].first) ]
  def first = book("first", @main)
  def second = book("second", @other)

  # The first has a date, a room and the north bed. The second has only its words, and the south bed
  def shelve_first(**more) = Htmseek::Shelf.items("main")["first"] = { title: "Compost", text: "All about compost.", room: "hall", isbn: "one", date: Date.new(2010, 1, 1), terms: bed("N"), **more }
  def shelve_second = Htmseek::Shelf.items("other")["second"] = { title: "Compost", text: "All about compost.", terms: bed("S") }

  def twins
    shelve_first && read(@main)
    shelve_second && read(@other)
    assert_equal first.node_ids, second.node_ids
  end

  def tags(node_id) = HTM.db[:node_tags].join(:tags, id: :tag_id).where(node_id:, Sequel[:node_tags][:deleted_at] => nil).order(:name).select_map(:name)
  def node_of(document) = Piece.where(version_id: document.versions_dataset.select(:id)).get(:node_id)

  # Nothing of the first is left with the second
  def assert_only_the_second(message = nil)
    assert_equal [ [ second.id ], [ second.id ], [], [], [] ],
                 [ "q=compost", "q=compost&f=term..beds%3Asouth", "q=compost&f=term..beds%3Anorth", "q=compost&f=facet.room.hall", "q=compost&y=2010" ].map { listed(it) }, message
    assert_equal %w[beds:south], tags(node_of(second)), message
    assert_whole_lists(@shelf, "", "q=compost", "f=term..beds%3Anorth", "y=2010")
  end

  # Notes the memory of the second, but does not make it the current version
  def begin_second
    shelve_second
    reading = @other.add_reading({})
    reading.take(@other.reader.list)
    without_models { store.send(:remember, Htmseek::Memory::Draft.new(second, second.versions.last)) }
    second.update(started_at: Time.now)
  end

  def finish_second = without_models { store.store(second, second.versions.last) }

  test "a source that loses one of them takes its terms away with it" do
    twins
    Htmseek::Shelf.items("main").delete("first")
    read(@main)

    assert_predicate first, :forgotten?
    assert_only_the_second
  end

  test "nothing is written for a document that is forgotten" do
    twins
    store.forget(first, by: "ann@example.org")
    [ -> { store.annotate([ first.id ]) }, -> { Htmseek::Memory::Annotation.new(first).call }, -> { without_models { store.store(first, first.versions.last) } } ].each do |again|
      again.call
      assert_only_the_second
    end
  end

  test "a source that is removed takes nothing to the other's memory" do
    twins
    store.forget(first, by: "ann@example.org")
    @main.remove
    assert_only_the_second
  end

  { "forgotten" => ->(test) { test.store.forget(test.first, by: "ann@example.org") }, "removed" => ->(test) { test.store.discard(Document.where(id: test.first.id)) } }.each do |how, go|
    test "one that is #{how} while the other is being imported leaves nothing for it" do
      shelve_first && read(@main)
      begin_second
      go.call(self)
      assert_empty HTM.db[:nodes].where(id: node_of(second)).get(:metadata).to_h.keys & NOBODYS
      finish_second

      assert_only_the_second
      assert_equal 0, Htmseek::Memory::Settling.new(@shelf).call
    end

    test "one that is #{how} is not counted when another's import of the same text breaks off" do
      shelve_first && read(@main)
      go.call(self)
      begin_second

      assert_whole_lists(@shelf, "", "q=compost", "y=2010", "f=facet.room.hall")
      assert_empty listed("q=compost")
      finish_second
      assert_only_the_second
    end
  end

  test "so it is with a memory that was forgotten before that was seen to" do
    shelve_first && read(@main)
    node, metadata = HTM.db[:nodes].where(id: node_of(first)).get(%i[id metadata])
    store.forget(first, by: "ann@example.org")
    HTM.db[:nodes].where(id: node).update(metadata: Sequel.pg_jsonb(metadata.to_h))
    begin_second
    assert_empty listed("q=compost")
    assert_whole_lists(@shelf, "", "q=compost")
    finish_second
    assert_only_the_second
  end

  test "whichever comes back has its own, however they went" do
    twins
    store.forget(first, by: "ann@example.org")
    store.forget(second, by: "ann@example.org")
    without_models { store.restore(second) }
    assert_only_the_second

    without_models { store.restore(first) }
    assert_equal [ [ first.id ] ] * 3, [ "q=compost", "q=compost&y=2010&f=facet.room.hall", "q=compost&f=term..beds%3Anorth" ].map { listed(it) }
    store.forget(second, by: "ann@example.org")
    assert_equal %w[beds:north], tags(node_of(first))
  end

  # HTM stretches the time of a memory over those that it merges into it
  { "forgotten" => ->(test) { test.store.forget(test.first, by: "ann@example.org") },
    "removed"   => ->(test) { test.store.discard(Document.where(id: test.first.id)) },
    "changed"   => ->(test) { test.without_models { test.store.store(test.first, Version.receive(test.first, "Something else.")) } },
    "dated anew" => ->(test) { test.store.change { Htmseek::Memory::Annotation.new(test.first).call { test.first.this.update(date: Date.new(2015, 1, 1)) && nil } } } }.each do |how, go|
    test "a document whose memory has taken in another one can be #{how}" do
      shelve_first && read(@main)
      node = node_of(first)
      HTM.db[:nodes].where(id: node).update(occurred_until: Time.new(2010, 6, 1))
      go.call(self)
      assert_nil HTM.db[:nodes].where(id: node).get(:occurred_until)
    end
  end

  test "what HTM wrote on a memory stays when it goes to the other" do
    twins
    HTM.db[:nodes].where(id: node_of(first)).update(metadata: Sequel.lit("metadata || '{\"enrichment\": {\"tags\": \"x\"}}'"))
    store.forget(first, by: "ann@example.org")
    assert_equal({ "tags" => "x" }, beside("second", @other)["enrichment"])
  end

  test "how many of a source are found as another one is known" do
    twins
    pipeline = Pipeline::Twins.new(@shelf)
    assert_equal({ @other.id => 1 }, pipeline.by_source)
    count = Pipeline.new(@shelf).counts_by_source[@other.id].values.sum
    assert_equal count - 1, listed("f=facet.source.#{@other.id}").size

    store.forget(first, by: "ann@example.org")
    assert_empty Pipeline::Twins.new(@shelf).by_source
  end
end
