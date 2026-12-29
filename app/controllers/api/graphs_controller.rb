# Every point and line of the collection as a page to take away
class Api::GraphsController < Api::BaseController
  include LimitedBySetting

  allow_unauthenticated_access
  # The count of the views that narrow: this reads more than any of them
  limit_by_setting "visitor_steps", within: Narrowed::WITHIN, with: :too_many, name: "narrowed", unless: :authenticated?

  # An attachment: the page has its script in it, which the policy of this
  # site does not let run
  def export
    return unless stale?(etag: whole_of_it)

    send_data Htmseek::Export.page(data.graph, title: collection.name, database: HTM.config.actual_database_name),
              filename: Htmseek::Export.file_name(collection.slug), type: "text/html", disposition: "attachment"
  end

  private
    # @return [Array] another one whenever the page would be: the collection and its revision, its name, and the page it is put in
    def whole_of_it
      [ *Htmseek::ResultSet::Place.new(collection, Htmseek.registry).digest, collection.name, File.mtime(Htmseek::Graph::TEMPLATE) ]
    end
end
