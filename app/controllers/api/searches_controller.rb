# HTM's searches, side by side
class Api::SearchesController < Api::BaseController
  include EventStream
  include LimitedBySetting

  allow_unauthenticated_access
  limit_by_setting "visitor_searches", within: 5.minutes, only: :create, unless: :authenticated?, with: :too_many

  def choices = json(Htmseek::Search.choices(data))

  # Events: "plan", then a "column" for each strategy as soon as it is there
  def create
    search = Htmseek::Search.new(body_json, data)
    events do |send|
      send.call(:plan, search.plan)
      Htmseek::Search::STRATEGIES.each { send.call(:column, search.column(it)) }
    end
  rescue Htmseek::Search::Refused => e
    refuse 400, e.message
  end
end
