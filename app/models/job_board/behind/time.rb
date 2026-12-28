# What was run in an hour or on a day, of all collections. What failed comes first.
class JobBoard::Behind::Time < JobBoard::Behind
  FIRST = { "failed" => 0, "again" => 1 }.freeze

  def title = board.span.label(times.first)
  def total = @total ||= runs.count

  def rows
    @rows ||= subjects(runs.order(Sequel.case(FIRST, 2, :outcome), Sequel.desc(:finished_at), :id).limit(limit).all, &:about).map do |run, about|
      run.values => { job:, step:, outcome: state, seconds:, error:, message:, finished_at: at }
      Row.new(what: JobBoard::Names.of(job, step, board.titles), about:, at:, state:, seconds:, message: message.presence || error)
    end
  end

  private
    def times = board.span.times(value)
    def runs  = Run.between(times)
end
