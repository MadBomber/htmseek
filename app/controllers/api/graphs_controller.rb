# The graph of a search as a page to take away: the documents that the Graph tab draws for the same query, with
# what hangs on them
class Api::GraphsController < Api::BaseController
  include Narrowed
  include Sized

  allow_unauthenticated_access

  # An attachment: the page has its script in it, which the policy of this
  # site does not let run
  def export
    unless_known(collection.name, File.mtime(Htmseek::Graph::TEMPLATE), size.documents) do
      send_data Htmseek::Export.page(graph, title:, database: HTM.config.actual_database_name),
                filename: Htmseek::Export.file_name(collection.slug), type: "text/html", disposition: "attachment"
    end
  end

  private
    # @return [String] the collection's name, and that it is not all of the search when it is not
    def title
      drawn, total = size.documents, result_set.total
      return collection.name if result_set.at_most?(drawn)

      "#{collection.name} (the first #{[ drawn, result_set.ids.size ].min} of #{"more than " unless result_set.exact?}#{total} documents)"
    end

    # @return [Hash] the documents of the query and what they have, and the links between them
    def graph
      drawn = result_set.dataset(limit: size.documents).graph
      Htmseek::Export.linked(drawn, Link.among(drawn[:points].select { it[:kind] == "article" }.pluck(:id), limit: Htmseek::Drawing::LINKS))
    end
end
