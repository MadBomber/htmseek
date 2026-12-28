# The Memory view: the caretakers and their cases, the health of the memory, its
# life so far. What the robots wrote is in Api::NotesController. All of it needs a login: it changes the
# memory, and it shows what visitors searched for.
class Api::MemoryController < Api::BaseController
  include EventStream

  rescue_from(Htmseek::Caretakers::Proposals::Gone) { render_error(409, it.message) }
  rescue_from(HTM::NotFoundError) { render_error(404, "This note is not there.") }
  rescue_from(ArgumentError, HTM::Error) { render_error(422, "HTM refuses this: #{it.message}") }

  # Starts looking for cases the first time; ask again until ready
  def caretakers
    status = queue.status
    json(ready: queue.ready?, model: Htmseek::Caretakers.settings[:model],
         teams: Htmseek::Caretakers::Words::TEAMS.map { |slug, words| { slug:, **words, **status[slug] } })
  end

  def look  = json(ready: Htmseek::Caretakers.queue.look_again.ready?)
  def cases = json(cases: Htmseek::Caretakers.cases(team(params[:team]), integer_param(:offset, 0, 0..100_000), integer_param(:limit, 12, 1..60), data))

  def ask
    name, key = body_json.values_at("team", "case")
    team(name)
    events do |send|
      proposal = Htmseek::Caretakers.proposals.ask(name, key.to_s, &send)
      proposal ? send.call(:proposal, proposal) : send.call(:undecided, {})
    rescue Htmseek::Caretakers::Proposals::Busy, Htmseek::Caretakers::Proposals::Gone => e
      send.call(:refusal, { error: e.message })
    end
  end

  def proposals
    open, applied = %w[open applied].map { Htmseek::Caretakers.proposals.list(it) }
    json(open:, applied:)
  end

  def apply     = json(reread(Htmseek::Caretakers.proposals.apply(params[:id])))
  def dismiss   = json(Htmseek::Caretakers.proposals.dismiss(params[:id]))
  def undo      = json(reread(Htmseek::Caretakers.proposals.undo(params[:id])))

  def health = json(params[:again] == "1" ? Htmseek::Health.fresh_report : Htmseek::Health.report)
  def life   = json(timeline: Htmseek::Health::Life.timeline, heat: Htmseek::Health::Life.heat(data), **Htmseek::Health::Life.recalls(data))

  def closeness
    json(state: queue.status["consolidator"][:state], limit: Htmseek::Caretakers.settings.dig(:consolidator, :max_distance).to_f,
         distances: queue.distances.map { it.round(4) })
  end

  private
    # The cases; looks for them the first time
    def queue = Htmseek::Caretakers.queue.look

    def team(name) = HTM::Robots.team_classes.key?(name) ? name : refuse(404, "There is no such team.")

    # The searches have results, and the page has names, from before the change
    def reread(result)
      Htmseek::Memory.forget_recalls
      Htmseek::Dataset.reload!
      result
    end
end
