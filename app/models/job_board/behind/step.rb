# What failed at a step, then the documents that wait for it
class JobBoard::Behind::Step < JobBoard::Behind
  def title     = step.title
  def total     = failures.size + step.waiting
  def rows      = @rows ||= failed(failures).then { [ *it, *waiting(limit - it.size) ] }
  def all_again = ({ step: value } if failures.size.positive?)

  private
    def step     = @step ||= board.steps.find { it.name == value }
    def failures = @failures ||= board.failures.where(step: value)

    # @param count [Integer]
    # @return [Array<Row>]
    def waiting(count)
      ids = count.positive? ? board.report.waiting_for(value, count) : []
      subjects(ids) { { "documents" => [ it ] } }.map { |_, about| Row.new(what: title, about:, state: "waiting") }
    end
end
