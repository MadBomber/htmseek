# The graph of a search as a page to take away: what the Graph tab draws for the same query, by the same scripts
class Api::GraphsController < Api::BaseController
  include Narrowed
  include Sized

  allow_unauthenticated_access

  # An attachment: the page has its scripts in it, which the policy of this
  # site does not let run
  def export
    unless_known(collection.name, Htmseek::Export.version, *size.to_h.values) do
      send_data Htmseek::Export.page(graph, themes: Htmseek.registry.themes),
                filename: Htmseek::Export.file_name(collection.slug), type: "text/html", disposition: "attachment"
      no_store if result_set.trouble
    end
  end

  private
    # @return [Hash] see Htmseek::Export.data
    def graph
      drawing = Htmseek::Drawing.new(result_set, size:).to_h
      Htmseek::Export.data(drawing, result_set.dataset(limit: size.documents).graph[:points], title: collection.name, wording: Htmseek::Manifest.new(collection).wording[:documents])
    end
end
