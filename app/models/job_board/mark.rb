# What was clicked on the page Jobs: a step, a time or an error, in the address as "step:tags"
JobBoard::Mark = Data.define(:kind, :value) do
  # @param text [String, nil]
  # @param board [JobBoard]
  # @return [JobBoard::Mark, nil] nil for what the page does not show
  def self.of(text, board)
    kind, value = text.to_s.split(":", 2)
    mark = new(kind:, value: value.to_s)
    mark if mark.on?(board)
  end

  # @param board [JobBoard]
  # @return [Boolean]
  def on?(board)
    case kind
    when "step"  then board.steps.any? { it.name == value }
    when "time"  then !board.span.times(value).nil?
    when "error" then board.collection && !value.empty?
    else false
    end
  end

  # @param board [JobBoard]
  # @return [JobBoard::Behind]
  def behind(board) = "JobBoard::Behind::#{kind.capitalize}".constantize.new(board, value)

  def to_s = "#{kind}:#{value}"
end
