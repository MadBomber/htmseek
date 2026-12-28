# The crew of robots that answers questions.
#
# Everybody may ask, a few times an hour. A visitor sees the pages of their own
# questions and those whose answer was kept; who is signed in sees all.
class Api::QuestionsController < Api::BaseController
  include EventStream

  MINE = 20 # questions a visitor's session remembers

  allow_unauthenticated_access only: %i[create follow stop current index show]
  rate_limit to: 5, within: 1.hour, only: :create, unless: :authenticated?, with: :too_many

  # Events: start, robot, plan, tool, tool_result, earlier, evidence, chart, delta, answer, page
  def create
    given = body_json
    after = given["after"].to_s.presence
    run   = Htmseek::Crew.ask(given["question"], after: (after if after && visible?(find(after))), data:)
    remember(run.id)
    stream(run)
  rescue Htmseek::Crew::Refused => e
    refuse 400, e.message
  rescue Htmseek::Crew::Busy => e
    refuse 409, mine?(Htmseek::Crew.current&.id) ? e.message : "The robots are answering someone else’s question. Try again in a minute or two."
  end

  # The run that is going on, from its first event on
  def follow = stream(my_run || refuse(404, "The crew is not working on anything of yours."))

  def stop    = json(stopped: !my_run&.stop!.nil?)
  def current = json(my_run&.then { { id: it.id, question: it.question } } || {})

  def index = json(Htmseek::Crew.pages.list.select { visible?(it) }.map { it.except(:run_id, :crew) })
  def show  = json(find(params[:id]).then { visible?(it) ? it : refuse(404, "This page is not there any more.") })

  # robot_lab-audit's log, for the Memory view
  def runs = json(Htmseek::Crew::RunLog.runs(limit: integer_param(:limit, 30, 1..200), pages: Htmseek::Crew.pages.list(limit: 200)))

  def destroy = json(removed: Htmseek::Crew.remove(params[:id]))

  def keep
    page = find(params[:id]) || refuse(404, "This page is not there any more.")
    json(kept: Htmseek::Crew.keep(page, keep: body_json.fetch("keep", true) == true)[:kept])
  rescue Htmseek::Crew::Refused => e
    refuse 400, e.message
  end

  private
    def find(id)       = Htmseek::Crew.pages.find(id)
    def my_run         = Htmseek::Crew.current&.then { it if mine?(it.id) }
    def mine?(id)      = authenticated? || session[:asked].to_a.include?(id)
    def remember(id)   = session[:asked] = [ *session[:asked], id ].last(MINE)

    # @param page [Hash, nil]
    def visible?(page)
      kept, id = page.to_h.values_at(:kept, :id)
      page && (kept || mine?(id))
    end

    # The run goes on when a reader leaves, but this thread must not wait with it
    def stream(run) = events { |send| run.follow(&relay(send)) }
end
