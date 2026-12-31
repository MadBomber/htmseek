# How far the documents of a collection are, and what failed
class JobBoard::Documents
  # @param collection [Collection]
  def initialize(collection) = @collection = collection

  def report   = @report ||= Pipeline::Report.new(@collection)
  def failures = @failures ||= Pipeline::Failures.new(@collection, @collection.documents_dataset)

  # @return [Array<Pipeline::Tally>]
  def steps = report.steps

  # @return [Array<Pipeline::Failures::Kind>]
  def errors = failures.by_error

  # @return [Hash{Symbol => Integer}] waiting: and failed: of the kept answers
  def answers = @answers ||= Htmseek::Memory::Answers.new(@collection).counts
end
