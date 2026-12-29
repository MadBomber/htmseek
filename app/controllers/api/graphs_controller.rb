# The graph of a search as a page to take away: the documents that the Graph tab draws for the same query, with
# what hangs on them
class Api::GraphsController < Api::BaseController
  include Narrowed

  allow_unauthenticated_access

  # An attachment: the page has its script in it, which the policy of this
  # site does not let run
  def export
    refuse 422, "These are too many to draw. Narrow the search until the Graph tab draws them." unless result_set.at_most?(limit)

    unless_known(collection.name, File.mtime(Htmseek::Graph::TEMPLATE), limit) do
      send_data Htmseek::Export.page(graph, title: collection.name, database: HTM.config.actual_database_name),
                filename: Htmseek::Export.file_name(collection.slug), type: "text/html", disposition: "attachment"
    end
  end

  private
    # @return [Integer] most documents that are drawn, as in the tab
    def limit = Htmseek::Settings.get("core", "graph_limit")

    # @return [Hash] the documents of the query and what they have, and the links between them
    def graph
      drawn = result_set.dataset(limit:).graph
      Htmseek::Export.linked(drawn, Link.among(drawn[:points].select { it[:kind] == "article" }.pluck(:id), limit: Htmseek::Drawing::LINKS))
    end
end
