# The crew of robots that answers questions.
#
# Everybody may ask, a few times an hour. A visitor sees the pages of their own
# questions and those whose answer was kept; who is signed in sees all.
#
# A question is asked of the documents that match the query it comes with: the crew
# sees no others (Htmseek::Crew::Reach). It counts for a visitor among the questions, and
# among all that asks a model.
class Api::QuestionsController < Api::BaseController
  include EventStream
  include Narrowed

  allow_unauthenticated_access only: %i[create follow stop current index show]
  skip_before_action :limit_steps, except: :create
  limit_by_setting "visitor_questions", within: 1.hour, only: :create, unless: :authenticated?, with: :too_many

  # Events: start (with query, total and how many are read), robot, plan, tool, tool_result, earlier, evidence, chart, delta, answer, page
  def create
    given = body_json
    run   = ask(given["question"], given["after"].to_s.presence)
    note(run)
    stream(run)
  rescue Htmseek::Crew::Refused => e
    refuse 400, e.message
  rescue Htmseek::Crew::Busy => e
    refuse 409, my_run ? e.message : "The robots are answering someone else’s question. Try again in a minute or two."
  end

  # The run that is going on, from its first event on
  def follow = stream(my_run || refuse(404, "The crew is not working on anything of yours."))

  def stop    = json(stopped: !my_run&.stop!.nil?)
  def current = json(my_run&.then { { id: it.id, question: it.question, query: it.reach.query } } || {})

  def index = json(crew.pages.list.select { visible?(it) }.map { it.except(:run_id, :crew) })
  def show  = json(find(params[:id]).then { visible?(it) ? it : refuse(404, "This page is not there any more.") })

  # robot_lab-audit's log, for the Memory view
  def runs = json(crew.runs(limit: integer_param(:limit, 30, 1..200)))

  def destroy = json(removed: crew.remove(params[:id]))

  def keep
    page = find(params[:id]) || refuse(404, "This page is not there any more.")
    json(kept: crew.keep(page, keep: body_json.fetch("keep", true) == true)[:kept])
  rescue Htmseek::Crew::Refused => e
    refuse 400, e.message
  end

  private
    # @return [Htmseek::Crew::Office]
    def crew           = Htmseek::Crew.for(collection)
    def find(id)       = crew.pages.find(id)
    def my_run         = crew.current&.then { it if mine?(it.id) }
    def mine?(id)      = authenticated? || asked.include?(id)

    # @param after [String, nil] id of the page it follows up on, if that may be seen
    # @return [Htmseek::Crew::Run]
    def ask(question, after) = crew.ask(question, after: (after if after && visible?(find(after)))) { Htmseek::Crew::Reach.of(result_set) }

    def asks_a_model? = true

    # The questions of this browser have a cookie of their own, which is sent only when one was taken. The
    # session goes with every answer that looked into it, as it was when that was asked for: one that ends
    # after a question would take away whose it is.
    #
    # @return [Array<String>] ids of runs
    def asked = cookies.encrypted[:asked].to_s.split(",")

    # Nobody could follow or stop a run that is not noted, so it ends
    #
    # @param run [Htmseek::Crew::Run]
    # @return [void]
    def note(run)
      ids = [ *asked, run.id ].last(Htmseek::Settings.get("core", "visitor_questions_remembered"))
      cookies.encrypted[:asked] = { value: ids.join(","), httponly: true, same_site: :lax }
    rescue StandardError => e
      run.stop!
      logger.error "HTMseek: a question could not be noted: #{e.class}: #{e.message}"
      refuse 500, "Your browser could not be told which question is yours, so it was not asked."
    end

    # @param page [Hash, nil]
    def visible?(page)
      kept, id = page.to_h.values_at(:kept, :id)
      page && (kept || mine?(id))
    end

    # The run goes on when a reader leaves, but this thread must not wait with it
    def stream(run) = events { |send| run.follow(&relay(send)) }
end
