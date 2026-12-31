# What is said about an error: in the log, on the page and beside an article
class ErrorReport
  attr_reader :error

  # @param error [Exception]
  def initialize(error) = @error = error

  def message = error.message
  def summary = "#{error.class}: #{message}"

  # @return [String, nil]
  def first_line = message.lines.first&.strip

  # Without the modules of the class, as there is little room beside an article
  def short = "#{error.class.name.demodulize}: #{message}"

  # @param lines [Integer] of the backtrace; an error that was never raised has none
  def with_backtrace(lines) = "#{summary}\n#{error.backtrace.to_a.first(lines).join("\n")}"
end
