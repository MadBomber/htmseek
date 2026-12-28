# The Memory view: the caretakers and their cases, the health of the memory, its
# life so far. What the robots wrote is in Api::NotesController. All of it needs a login: it changes the
# memory, and it shows what visitors searched for.
class Api::MemoryController < Api::BaseController
  include EventStream

  rescue_from(Atlas::Caretakers::Proposals::Gone) { render_error(409, it.message) }
  rescue_from(HTM::NotFoundError) { render_error(404, "This note is not there.") }
  rescue_from(ArgumentError, HTM::Error) { render_error(422, "HTM refuses this: #{it.message}") }

  # Starts looking for cases the first time; ask again until ready
  def caretakers
    status = queue.status
    json(ready: queue.ready?, model: Atlas::Caretakers.settings[:model],
         teams: Atlas::Caretakers::Words::TEAMS.map { |slug, words| { slug:, **words, **status[slug] } })
  end

  def look  = json(ready: Atlas::Caretakers.queue.look_again.ready?)
  def cases = json(cases: Atlas::Caretakers.cases(team(params[:team]), integer_param(:offset, 0, 0..100_000), integer_param(:limit, 12, 1..60), data))

  def ask
    name, key = body_json.values_at("team", "case")
    team(name)
    events do |send|
      proposal = Atlas::Caretakers.proposals.ask(name, key.to_s, &send)
      proposal ? send.call(:proposal, proposal) : send.call(:undecided, {})
    rescue Atlas::Caretakers::Proposals::Busy, Atlas::Caretakers::Proposals::Gone => e
      send.call(:refusal, { error: e.message })
    end
  end

  def proposals
    open, applied = %w[open applied].map { Atlas::Caretakers.proposals.list(it) }
    json(open:, applied:)
  end

  def apply     = json(reread(Atlas::Caretakers.proposals.apply(params[:id])))
  def dismiss   = json(Atlas::Caretakers.proposals.dismiss(params[:id]))
  def undo      = json(reread(Atlas::Caretakers.proposals.undo(params[:id])))

  def health = json(params[:again] == "1" ? Atlas::Health.fresh_report : Atlas::Health.report)
  def life   = json(timeline: Atlas::Health::Life.timeline, heat: Atlas::Health::Life.heat(data), **Atlas::Health::Life.recalls(data))

  def closeness
    json(state: queue.status["consolidator"][:state], limit: Atlas::Caretakers.settings.dig(:consolidator, :max_distance).to_f,
         distances: queue.distances.map { it.round(4) })
  end

  private
    # The cases; looks for them the first time
    def queue = Atlas::Caretakers.queue.look

    def team(name) = HTM::Robots.team_classes.key?(name) ? name : refuse(404, "There is no such team.")

    # The searches have results, and the page has names, from before the change
    def reread(result)
      Atlas::Memory.forget_recalls
      Atlas::Dataset.reload!
      result
    end
end
