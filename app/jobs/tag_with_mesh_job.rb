# Gives articles the MeSH headings of their PubMed records. PubMed adds those
# some weeks after an article appears, so the ones without are asked about again.
class TagWithMeshJob < ApplicationJob
  queue_as :feeds

  def perform
    HTM::Jobs::Runner.connect!
    note = tag
    ImportQueue.current.update!(mesh_checked_at: Time.current, mesh_note: note)
  rescue *PubmedMesh::ERRORS => e
    ImportQueue.current.update!(mesh_note: "PubMed could not be asked for the headings: #{e.message.lines.first&.strip}".truncate(250))
  end

  private
    # @return [String] what was done
    def tag
      return "MeSH is not in this database. README.md says how to import it." unless PubmedMesh.imported?

      nodes = PubmedMesh.untagged({ "source" => "pubmed" })
      return "Every article has its headings." if nodes.empty?

      tagged = PubmedMesh.tag_all(nodes).size
      ImportQueue.changed! if tagged.positive?
      report(tagged, nodes.size)
    end

    def report(tagged, asked)
      return "Every article has its headings." if tagged == asked

      "#{tagged} of #{asked} articles without headings got them. PubMed has none for the rest yet."
    end
end
