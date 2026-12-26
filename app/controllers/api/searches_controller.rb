# HTM's searches, side by side
class Api::SearchesController < Api::BaseController
  include EventStream

  allow_unauthenticated_access
  rate_limit to: 20, within: 5.minutes, only: :create, unless: :authenticated?, with: :too_many

  def choices = json(Atlas::Search.choices(data))

  # Events: "plan", then a "column" for each strategy as soon as it is there
  def create
    search = Atlas::Search.new(body_json, data)
    events do |send|
      send.call(:plan, search.plan)
      Atlas::Search::STRATEGIES.each { send.call(:column, search.column(it)) }
    end
  rescue Atlas::Search::Refused => e
    refuse 400, e.message
  end
end
