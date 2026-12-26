# Every point and line, and the same as a page to take away
class Api::GraphsController < Api::BaseController
  allow_unauthenticated_access

  def show = json(Atlas::Export.columns(data.graph))

  # An attachment: the page has its script in it, which the policy of this
  # site does not let run
  def export
    send_data Atlas::Export.page(data.graph, database: HTM.config.actual_database_name),
              filename: Atlas::Export::FILE_NAME, type: "text/html", disposition: "attachment"
  end
end
