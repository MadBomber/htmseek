require "test_helper"

# The two jobs that ask PubMed for what the feed does not have, without PubMed
class MeshAndAffiliationJobsTest < ActiveSupport::TestCase
  MARK = { "source" => "pubmed" }.freeze

  setup { @collection = make_collection }

  def tag(imported: true, untagged: [], tagged: [])
    PubmedMesh.stub(:imported?, imported) do
      PubmedMesh.stub(:untagged, ->(mark) { assert_equal MARK, mark and untagged }) do
        PubmedMesh.stub(:tag_all, ->(nodes) { tagged.is_a?(Exception) ? raise(tagged) : tagged }) { TagWithMeshJob.perform_now(@collection.id) }
      end
    end
    @collection.refresh.notes["MeSH headings"]
  end

  test "without MeSH in the database the note says so" do
    said = tag(imported: false)

    assert_equal "MeSH is not in this database. README.md says how to import it.", said
  end

  test "when no article is without headings nothing changes" do
    assert_equal "Every article has its headings.", tag
    assert_equal 0, @collection.refresh.revision
  end

  test "headings that were found change the memory and the note says how many articles got them" do
    said = tag(untagged: %i[a b c], tagged: [ 2 ])

    assert_equal "1 of 3 articles without headings got them. PubMed has none for the rest yet.", said
    assert_equal 1, @collection.refresh.revision
  end

  test "when PubMed has none yet the memory did not change" do
    assert_equal "0 of 2 articles without headings got them. PubMed has none for the rest yet.", tag(untagged: %i[a b])
    assert_equal 0, @collection.refresh.revision
  end

  test "when PubMed cannot be asked the note says why, cut short" do
    said = tag(untagged: %i[a], tagged: SocketError.new("no route#{"x" * 300}\nsecond line"))

    assert_match(/\APubMed could not be asked for the headings: no routex+\.\.\.\z/, said)
    assert_equal 250, said.size
  end

  test "what is said of one collection is said of no other" do
    tag
    assert_empty make_collection.refresh.notes.to_h
    @collection.note("Other", "x")
    assert_equal({ "MeSH headings" => "Every article has its headings.", "Other" => "x" }, @collection.notes.to_h)
  end

  def add(missing:, added: 0)
    PubmedAffiliations.stub(:missing, ->(mark) { assert_equal MARK, mark and missing }) do
      PubmedAffiliations.stub(:add, ->(_rows) { added.is_a?(Exception) ? raise(added) : added }) { AddAffiliationsJob.perform_now(@collection.id) }
    end
    @collection.refresh.revision
  end

  test "affiliations that were added change the memory" do
    assert_equal 1, add(missing: [ :row ], added: 1)
  end

  test "nothing missing, or nothing found, changes nothing" do
    assert_equal 0, add(missing: [], added: RuntimeError.new("add is not asked"))
    assert_equal 0, add(missing: [ :row ], added: 0)
  end

  test "when PubMed cannot be asked for affiliations the job ends quietly" do
    assert_equal 0, add(missing: [ :row ], added: Timeout::Error.new("slow"))
  end

  test "each collection with such a source is asked about, once" do
    make_source("a")
    make_source("b")
    make_source("a", collection: other = make_collection)
    make_collection

    asked = []
    TagWithMeshJob.stub(:perform_later, ->(id) { asked << id }) { TagWithMeshJob.for_each("pubmed") }
    assert_equal [ @collection.id, other.id ], asked
  end

  test "the work is done within the collection, and none is done for one that is gone" do
    homes = []
    PubmedAffiliations.stub(:missing, ->(_) { homes << HTM::Namespace.home and [] }) { [ @collection.id, 0 ].each { AddAffiliationsJob.perform_now(it) } }

    assert_equal [ @collection.namespace ], homes
  end
end
