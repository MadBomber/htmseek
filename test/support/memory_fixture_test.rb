require "test_helper"
require "tmpdir"
require_relative "memory_slice"
require_relative "feed_fixture"

class MemoryFixtureTest < ActiveSupport::TestCase
  self.takes_back = false
  self.use_transactional_tests = false # each test puts back what it changed

  setup    { @fixture = MemoryFixture.new.load! }
  teardown { MemoryFixture.new.load!(replace: true) }

  test "an embedding is packed and unpacked" do
    assert_equal "{1:127,3:-127}/2000", MemoryFixture.unpack(MemoryFixture.pack([ 127, 0, -127 ]))
  end

  test "everything in the files is in the memory, however often it is loaded" do
    once = contents
    @fixture.load!
    assert_equal once, contents
    assert_equal MemoryFixture::TABLES.to_h { [ it, @fixture.rows(it).size ] }, MemoryFixture::TABLES.to_h { [ it, HTM.db[it.to_sym].count ] }
    assert_predicate @fixture, :loaded?
  end

  test "what is written on its memories is in line with its documents" do
    assert_equal 0, Htmseek::Memory::Settling.new(fixture_collection).call
  end

  test "a database that an older htm made is brought up to date" do
    HTM.db.drop_table(:step_failures)
    HTM.db[:schema_migrations].where(version: "00027").delete
    assert_predicate @fixture, :behind?
    capture_io { @fixture.load! }
    refute_predicate @fixture, :behind?
    assert HTM.db.table_exists?(:step_failures)
  end

  test "a database that is not for tests is never migrated" do
    @fixture.stub(:name, "htm_pubmed") do
      @fixture.stub(:behind?, true) do
        HTM::Database.stub(:migrate, -> { flunk "migrated" }) { assert_raises(MemoryFixture::Refused) { @fixture.load! } }
      end
    end
  end

  test "new rows go after those of the fixture" do
    id = HTM.db[:tags].insert(name: "made-in-a-test")
    assert_operator id, :>, @fixture.rows(:tags).map { it["id"] }.max
  end

  test "an index for the embeddings is there afterwards" do
    assert_equal 1, HTM.db[:pg_indexes].where(tablename: "nodes").where(Sequel.like(:indexdef, "% hnsw %")).count
  end

  test "somebody's own memories are left alone, unless they may be replaced" do
    HTM.db[:nodes].where(id: HTM.db[:nodes].min(:id)).update(content_hash: "somebody's")
    refute_predicate @fixture, :ours?
    assert_match "REPLACE=1", assert_raises(MemoryFixture::Foreign) { @fixture.load! }.message
    assert_raises(MemoryFixture::Foreign) { @fixture.empty! }
    assert_equal @fixture.rows(:nodes).size, HTM.db[:nodes].count
    assert_predicate @fixture.load!(replace: true), :loaded?
  end

  test "a database that is not for tests is never emptied" do
    @fixture.stub(:name, "htm_pubmed") do
      assert_raises(MemoryFixture::Refused) { @fixture.load!(replace: true) }
      assert_raises(MemoryFixture::Refused) { @fixture.empty! }
    end
    assert_predicate @fixture, :loaded?
  end

  test "an empty memory is ours, but not loaded" do
    @fixture.empty!
    assert_equal [ true, false ], [ @fixture.ours?, @fixture.loaded? ]
  end

  test "what a search left is taken away" do
    before = contents
    HTM.db[:recall_logs].insert(query: "x", strategy: "vector", robot_id: HTM.db[:robots].insert(name: "Somebody"))
    HTM.db[:nodes].update(access_count: Sequel[:access_count] + 1, last_accessed: Time.now)
    @fixture.forget_searches!
    assert_equal before, contents
  end

  test "nothing private is in it" do
    text = Dir[File.join(MemoryFixture::FOLDER, "*.jsonl")].sum("") { File.read(it) }
    refute_match(/[\w.]+@[\w-]+\.\w{2,}/, text)
    refute_includes text, "/Users/"
    assert_operator text.bytesize, :<, 2_000_000
  end

  private
    # A row for each row, without the tables' own search columns
    def contents = MemoryFixture::TABLES.to_h { |table| [ table, HTM.db.fetch("SELECT md5(string_agg(t::text, '|' ORDER BY t.id)) AS sum FROM #{table} t").first[:sum] ] }
end

class FixtureCollectionTest < ActiveSupport::TestCase
  test "the memory is a collection, with a document for each article" do
    collection = fixture_collection
    domain     = %w[biomedical ward].find { Htmseek.registry.domain(it) }
    documents  = collection.documents

    assert_equal [ "default", "atlas", true, domain ], collection.values.values_at(:namespace, :answers_namespace, :public, :domain)
    assert_equal 43, documents.size
    assert(documents.all? { it.stored? && it.node_ids == [ it.id ] && it.people.any? })
    assert_equal [ domain ], collection.within { HTM::Domain.active.names }
    assert_empty HTM.db[:nodes].where(namespace: Htmseek::NOWHERE).all
  end
end

# Cuts a fixture out of the fixture: small enough to look at
class MemorySliceTest < ActiveSupport::TestCase
  test "the numbers of a vector go to the last that is not 0" do
    assert_equal [ 0.5, 0.0, -0.25 ], MemorySlice.numbers("{1:0.5,3:-0.25}/4")
  end

  test "one article brings what belongs to it, and nothing else" do
    MemoryFixture.new.load!
    cut   = MemorySlice.new(HTM.db, %w[28400376]).tables
    ids   = cut["nodes"].map { it["id"] }
    facts = cut["nodes"].select { it["epistemic_status"] == "extracted" }
    assert_equal MemorySlice::FACTS, facts.size
    assert_equal 1, cut["nodes"].count { it["epistemic_status"] == "asserted" }
    assert_empty cut["node_links"].flat_map { it.values_at("from_node_id", "to_node_id") } - ids
    assert_empty cut["node_entities"].map { it["entity_id"] } - cut["entities"].map { it["id"] }
    assert_empty cut["node_tags"].map { it["tag_id"] } - cut["tags"].map { it["id"] }
  end

  test "the same memory gives the same files" do
    MemoryFixture.new.load!
    first, second = Array.new(2) do
      Dir.mktmpdir do |folder|
        MemorySlice.new(HTM.db, %w[28400376 18277183]).write(folder)
        Dir[File.join(folder, "*")].sort.to_h { [ File.basename(it), File.read(it) ] }
      end
    end
    assert_equal first, second
    assert_equal MemoryFixture::TABLES.map { "#{it}.jsonl" }.sort, first.keys
  end

  test "the numbers are read without the comments" do
    assert_includes MemorySlice.pmids, "28400376"
    assert MemorySlice.pmids.all?(/\A\d+\z/)
  end
end

class FeedFixtureTest < ActionDispatch::IntegrationTest
  test "the sources have the fixture's articles, and their pages can be opened" do
    collection = fixture_collection
    sources    = FeedFixture.load!(collection)

    assert_equal [ 17, 14, 9 ], sources.map { it.documents_dataset.count }
    assert_equal [ 1, 2 ], [ collection.documents_dataset.waiting.count, collection.documents_dataset.first(key: "28400376").source_ids.size ]
    sign_in
    [ collection_sources_path(collection), *sources.map { collection_source_path(collection, it) } ].each do |path|
      get path
      assert_response :success
    end
  end
end
