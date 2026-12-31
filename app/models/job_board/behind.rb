# The jobs behind a mark of the page Jobs. For each kind of mark there is a class that knows #title, what was
# clicked in words, #total, how many jobs there are, and #rows, the first of them.
class JobBoard::Behind
  # what: title of the step or job, about: subjects, at: when, state: waiting, done, again or failed, seconds: that
  # it took, message: what went wrong, again: step: and document: to have it done again
  Row = Struct.new(:what, :about, :at, :state, :seconds, :message, :again, keyword_init: true)

  attr_reader :board, :value, :limit

  # @param board [JobBoard]
  # @param value [String] of the mark
  # @param limit [Integer] of rows
  def initialize(board, value, limit: Htmseek::Settings.get("core", "job_rows_shown"))
    @board = board
    @value = value
    @limit = limit
  end

  def title = value

  # @return [Hash, nil] step: or error: of all that failed here, if anything did
  def all_again = nil

  private
    # @param things [Array]
    # @yieldparam thing [Object]
    # @yieldreturn [Hash] what it is about, as in Run
    # @return [Hash{Object => Array<JobBoard::Subjects::Subject>}]
    def subjects(things)
      abouts = things.index_with { yield(it).to_h }
      known  = JobBoard::Subjects.new(abouts.values)
      abouts.transform_values { known.of(it) }
    end

    # @param failures [Pipeline::Failures]
    # @return [Array<Row>] the last one first
    def failed(failures)
      subjects(failures.latest(limit)) { { "documents" => [ it.document.id ] } }.map do |failure, about|
        failure.to_h => { document:, step:, name:, error:, message:, at: }
        Row.new(what: step, about:, at:, state: "failed", message: "#{error}: #{message}", again: { step: name, document: document.id })
      end
    end
end
