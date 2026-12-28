# Gives articles the MeSH headings of their PubMed records. PubMed adds those
# some weeks after an article appears, so the ones without are asked about again.
class TagWithMeshJob < CollectionJob
  queue_as :feeds

  # @param _collection_id [Integer]
  def perform(_collection_id)
    HTM::Jobs::Runner.connect!
    said = tag
    note(mesh_checked_at: Time.current, mesh_note: said)
  rescue *PubmedMesh::ERRORS => e
    note(mesh_note: "PubMed could not be asked for the headings: #{ErrorReport.new(e).first_line}".truncate(250))
  end

  private
    def note(**facts) = ImportQueue.current.update!(**facts)

    # @return [String] what was done
    def tag
      return "MeSH is not in this database. README.md says how to import it." unless PubmedMesh.imported?

      tag_these(PubmedMesh.untagged(Htmseek::Origin::PUBMED))
    end

    # PubMed is not asked when there is nothing to ask about
    def tag_these(nodes)
      asked  = nodes.size
      tagged = asked.zero? ? 0 : PubmedMesh.tag_all(nodes).size
      collection.changed! if tagged.positive?
      report(tagged, asked)
    end

    def report(tagged, asked)
      return "Every article has its headings." if tagged == asked

      "#{tagged} of #{asked} articles without headings got them. PubMed has none for the rest yet."
    end
end
