# frozen_string_literal: true

require "test_helper"
require "support/htm_command"

# What the htm command wrote, as documents of a collection
class CoreMemoriesTest < ActiveSupport::TestCase
  include HtmCommand

  setup do
    @place      = "notes-#{SecureRandom.hex(3)}"
    @collection = make_collection
  end

  teardown { @folders&.each { FileUtils.rm_rf(it) } }

  def remember(text, **) = htm(@place) { it.remember(text, **) }
  def attach(**)  = Source.create(collection_id: @collection.id, kind: "memories", name: "My notes", where: @place, every_hours: 1, **)
  def source      = @source ||= attach
  def documents   = Document.where(collection_id: @collection.id).live.order(:id)
  def titles      = documents.select_map(:title)
  def document(title) = Document.first(collection_id: @collection.id, title:)

  # A reading, and the import of what it brought, each as its job does it
  def read(reader: source.reader)
    reading = source.add_reading({})
    reading.take(reader.list, reader:)
    made_up { source.documents_dataset.live.waiting.all.each(&:import) }
    reading.refresh
  end

  def asked_while
    calls.clear
    yield
    calls.dup
  end

  def found(words) = Htmseek::ResultSet.new(Htmseek::Query.read("q=#{words}"), @collection.refresh).ids.map { Document[it].title }

  test "a memory is found, with what HTM has of it, and no model is asked" do
    remember("Ferns like shade, says Ann Lee.", tags: [ "garden:shade" ])

    assert_empty asked_while { read }
    assert_equal [ "Ferns like shade, says Ann Lee." ], titles
    assert_equal titles, found("ferns")
    shown = Htmseek::Reader.new(@collection).article(documents.first.id)
    assert_equal %w[fern shade], shown[:tags].map { it[:name].split(":").last }.sort
    assert_equal [ "Ann Lee" ], shown[:entities].pluck(:name)
    assert_equal 1, shown[:propositions].size
    assert_equal Date.current, documents.first.date
  end

  test "the pieces of a file are one document" do
    beds  = Array.new(30) { "Row #{it} has ferns that were planted in spring by hand." }.join(" ")
    place = folder("garden.md" => "---\ntitle: Garden plan\n---\n# Beds\n\n#{beds}\n\n# Water\n\nThe pump stands by the shed.\n", "tools.md" => "The spade is in the shed.\n")
    htm(@place) { it.load_directory(place) }

    assert_equal %i[embedding_generator], asked_while { read }.uniq
    assert_equal [ "Garden plan", "tools.md" ], titles.sort
    assert_equal "# Beds\n\n#{beds}\n\n# Water\n\nThe pump stands by the shed.", document("Garden plan").current_version.text
    assert_operator HTM.db[:nodes].where(namespace: @place).exclude(source_id: nil).count, :>, 2
  end

  test "a file of more than 8,000 characters is cut, and every piece has what its part had" do
    text = Array.new(160) { "Sentence #{it} tells where the #{it < 80 ? "pump" : "fern"} of this garden stands." }.join("\n\n")
    htm(@place) { it.load_directory(folder("long.md" => text)) }

    assert_operator text.size, :>, 8_000
    assert_equal %i[embedding_generator], asked_while { read }.uniq
    assert_equal text, documents.first.current_version.text
    assert_operator documents.first.node_ids.size, :>, 1
    @collection.within do
      assert_equal [ [ "garden:pump" ], [ "garden:fern" ] ], documents.first.node_ids.values_at(1, -1).map { HTM::Models::Node[it].tag_names }
    end
  end

  test "what is changed, forgotten, restored or superseded there follows at the next reading" do
    place = folder("tools.md" => "The spade is in the shed.\n")
    pump  = remember("The pump was mended on Monday.")
    fern  = remember("Ferns want sun.")
    htm(@place) { it.load_directory(place) }
    read
    assert_equal 3, titles.size

    File.write(File.join(place, "tools.md"), "The spade is in the shed.\n\nSo is the rake.\n")
    htm(@place) { |own| own.load_directory(place, force: true) && own.forget(pump) }
    remember("Ferns want shade.", supersedes: [ fern ])
    read
    assert_equal [ "Ferns want shade.", "tools.md" ], titles.sort
    assert_match(/So is the rake/, document("tools.md").current_version.text)
    assert_equal 1, document("tools.md").versions_dataset.count

    htm(@place) { it.restore(pump) }
    read
    assert_includes titles, "The pump was mended on Monday."
    assert_equal [ "The pump was mended on Monday." ], found("pump")
  end

  test "what a robot concluded is not brought in, before it was confirmed" do
    pump  = remember("The pump was mended on Monday.")
    guess = remember("The pump will last until spring.", status: "inferred", confidence: 0.6, evidence: [ pump ])
    remember("Somebody borrowed the spade.", status: "hypothesis", confidence: 0.3)

    assert_equal [ "memory:#{pump}" ], source.reader.list.entries.map(&:key)
    read
    assert_equal [ "The pump was mended on Monday." ], titles

    seen = remember("In April the pump still ran.")
    htm(@place) { it.confirm(guess, evidence: [ seen ]) }
    read
    assert_equal [ "In April the pump still ran.", "The pump was mended on Monday.", "The pump will last until spring." ], titles.sort
    assert_empty found("spade")
  end

  test "a place where there are only conclusions has nothing to bring in" do
    remember("Somebody borrowed the spade.", status: "hypothesis", confidence: 0.3)

    assert_match(/has no memories in this database/, Htmseek::Core::Memories.check(@place).sole)
    assert_not_includes Htmseek::Memory::Originals.namespaces, @place
  end

  test "of two that contradict each other both stay, as in HTM" do
    sun, shade = [ "Ferns want sun.", "Ferns want shade." ].map { remember(it) }
    htm(@place) { HTM::Models::NodeLink.link(from: sun, to: shade, kind: :contradicts, process: "contradiction_detector") }
    read

    assert_equal [ "Ferns want shade.", "Ferns want sun." ], titles.sort
  end

  test "what the htm command wrote stays as it is, whatever happens here" do
    place = folder("tools.md" => "The spade of Ann Lee is in the shed.\n")
    remember("Ferns like shade, says Ann Lee.", tags: [ "garden:shade" ])
    remember("The pump was mended on Monday.")
    htm(@place) { it.load_directory(place) }
    before = rows(@place)

    read
    assert_equal before, rows(@place), "a reading"

    document("tools.md").then { |one| made_up { Htmseek::Memory::Store.new(@collection).revise(one, Htmseek::Document.new(title: "tools.md", text: "Another text."), replaces: true) && one.refresh.import } }
    assert_equal before, rows(@place), "a changed copy"

    Htmseek::Memory::Store.new(@collection).forget(document("The pump was mended on Monday."), by: "me@example.org")
    read
    assert_equal before, rows(@place), "a forgotten copy"
    assert_not_includes titles, "The pump was mended on Monday."

    source.remove
    assert_empty Document.where(collection_id: @collection.id).all
    assert_empty HTM.db[:nodes].where(namespace: @collection.namespace, deleted_at: nil).all
    assert_equal before, rows(@place), "the source removed"
  end

  test "a memory that is written during a reading comes with the next one" do
    remember("Ferns like shade.")
    test    = self
    reader  = source.reader
    written = false
    reader.define_singleton_method(:fetch) { |entry| written ||= test.remember("The pump was mended.") && super(entry) || true; super(entry) }

    assert_equal [ 1, 0 ], read(reader:).then { [ it.added, it.gone ] }
    assert_equal [ 1, 0 ], read.then { [ it.added, it.gone ] }
    assert_equal [ "Ferns like shade.", "The pump was mended." ], titles.sort
  end

  test "one that is forgotten during a reading is no failure" do
    id     = remember("Ferns like shade.")
    reader = source.reader
    list   = reader.list
    htm(@place) { it.forget(id) }

    assert_raises(Htmseek::Gone) { reader.fetch(list.entries.sole) }
  end

  test "beside the documents of another collection, only what no document holds is read" do
    other = make_collection(namespace: @place)
    remember_document("x", source: nil, collection: other, title: "An article", text: "An article on ferns.")
    remember("My own note on ferns.")
    before = rows(@place)
    read

    assert_equal [ "My own note on ferns." ], titles
    assert_equal before, rows(@place)
  end

  test "another domain asks for tags and names, and keeps those that were given by hand" do
    remember("Ferns like shade, says Ann Lee.", tags: [ "garden:shade" ])
    HTM.db[:nodes].where(namespace: @place).update(metadata: Sequel.lit("jsonb_set(jsonb_set(metadata, '{enrichment,tags,domain}', '[\"other\"]'), '{enrichment,entities,domain}', '[\"other\"]')"))

    assert_equal %i[entity_extractor tag_extractor], asked_while { read }.sort
    @collection.within { assert_includes HTM::Models::Node[documents.first.node_id].tag_names, "garden:shade" }
  end

  test "a vector of another model is not taken" do
    remember("Ferns like shade.")
    HTM.db[:nodes].where(namespace: @place).update(metadata: Sequel.lit("jsonb_set(metadata, '{enrichment,embedding,model}', '\"another\"')"))

    assert_equal %i[embedding_generator], asked_while { read }.uniq
  end

  test "a place is refused in words when nothing can be read there" do
    remember("Ferns like shade.")

    assert_empty Htmseek::Core::Memories.check(@place)
    assert_match(/has no memories in this database\. There are some in: .*#{@place}/, Htmseek::Core::Memories.check("#{@place}x").sole)
    assert_match(/must start with/, Htmseek::Core::Memories.check("a b").sole)
    assert_match(/robots keep/, Htmseek::Core::Memories.check(@collection.answers_namespace).sole)
  end

  test "a collection does not read its own namespace, where a copy would be the original" do
    other = make_collection(namespace: @place)
    remember("Ferns like shade.")
    error = assert_raises(Sequel::ValidationFailed) { Source.create(collection_id: other.id, kind: "memories", name: "Own", where: @place, every_hours: 1) }

    assert_match(/Attach it to another collection/, error.message)
  end

  test "the facet of the sources is still that of every collection" do
    assert_includes Htmseek.registry.facets_for(kinds: [ "shelf" ]).map(&:key), Htmseek::Core::SOURCE.key
  end
end
