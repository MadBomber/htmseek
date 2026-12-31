# What the robots wrote, for the Memory view. It needs a login, as the rest of that view.
class Api::NotesController < Api::BaseController
  rescue_from(HTM::NotFoundError) { render_error(404, "This note is not there.") }
  rescue_from(ArgumentError, HTM::Error) { render_error(422, "HTM refuses this: #{it.message}") }

  def index   = json(notes: robots_notes.all(data))
  def forget  = json(forgotten: changed { robots_notes.forget(it) })
  def restore = json(restored: changed { robots_notes.restore(it) })

  private
    # @return [Htmseek::Health::Notes]
    def robots_notes = Htmseek::Health::Notes.new(collection.answers_namespace)

    # The searches have results from before the change
    def changed = yield(params[:id].to_i).tap { Htmseek::Memory.forget_recalls }
end
