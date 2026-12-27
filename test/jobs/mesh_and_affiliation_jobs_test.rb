require "test_helper"

# The two jobs that ask PubMed for what the feed does not have, without PubMed
class MeshAndAffiliationJobsTest < ActiveSupport::TestCase
  MARK = { "source" => "pubmed" }.freeze

  def tag(imported: true, untagged: [], tagged: [])
    PubmedMesh.stub(:imported?, imported) do
      PubmedMesh.stub(:untagged, ->(mark) { assert_equal MARK, mark and untagged }) do
        PubmedMesh.stub(:tag_all, ->(nodes) { tagged.is_a?(Exception) ? raise(tagged) : tagged }) { TagWithMeshJob.perform_now }
      end
    end
    ImportQueue.current
  end

  test "without MeSH in the database the note says so" do
    queue = tag(imported: false)

    assert_equal "MeSH is not in this database. README.md says how to import it.", queue.mesh_note
    assert_not_nil queue.mesh_checked_at
  end

  test "when no article is without headings nothing changes" do
    assert_equal "Every article has its headings.", tag.mesh_note
    assert_equal 0, ImportQueue.revision
  end

  test "headings that were found change the memory and the note says how many articles got them" do
    queue = tag(untagged: %i[a b c], tagged: [ 2 ])

    assert_equal "1 of 3 articles without headings got them. PubMed has none for the rest yet.", queue.mesh_note
    assert_equal 1, ImportQueue.revision
  end

  test "when PubMed has none yet the memory did not change" do
    assert_equal "0 of 2 articles without headings got them. PubMed has none for the rest yet.", tag(untagged: %i[a b]).mesh_note
    assert_equal 0, ImportQueue.revision
  end

  test "when PubMed cannot be asked the note says why, cut short, and the time of the last check stays" do
    queue = tag(untagged: %i[a], tagged: SocketError.new("no route#{"x" * 300}\nsecond line"))

    assert_match(/\APubMed could not be asked for the headings: no routex+\.\.\.\z/, queue.mesh_note)
    assert_equal 250, queue.mesh_note.size
    assert_nil queue.mesh_checked_at
  end

  def add(missing:, added: 0)
    PubmedAffiliations.stub(:missing, ->(mark) { assert_equal MARK, mark and missing }) do
      PubmedAffiliations.stub(:add, ->(_rows) { added.is_a?(Exception) ? raise(added) : added }) { AddAffiliationsJob.perform_now }
    end
    ImportQueue.revision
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
end
