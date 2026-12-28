# Every point and line, and the same as a page to take away
class Api::GraphsController < Api::BaseController
  allow_unauthenticated_access

  def show = json(Htmseek::Export.columns(data.graph))

  # An attachment: the page has its script in it, which the policy of this
  # site does not let run
  def export
    send_data Htmseek::Export.page(data.graph, title: collection.name, database: HTM.config.actual_database_name),
              filename: Htmseek::Export.file_name(collection.slug), type: "text/html", disposition: "attachment"
  end
end
