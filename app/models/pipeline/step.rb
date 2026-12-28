# One step of the pipeline, and the SQL that says how far a document is with it.
# A step with several memories is as far as the one that is worst off, so the levels
# are numbers of which the highest counts.
#
# name: see Pipeline::Tally, column: of the rows of Pipeline::Levels, level: SQL
Pipeline::Step = Data.define(:name, :column, :title, :level) do
  # @param level [Integer]
  # @return [String] one of Pipeline::STATES
  def self.state(level) = self::NAMES.fetch(level)

  # @param done [Sequel::SQL::Expression]
  # @param failed [Sequel::SQL::Expression]
  # @param none [Sequel::SQL::Expression, nil] when it is not for this document, or not yet
  # @return [Sequel::SQL::CaseExpression]
  def self.level(done:, failed:, none: nil)
    Sequel.case([ *([ [ none, nil ] ] if none), [ done, self::DONE ], [ failed, self::FAILED ] ], self::WAITING)
  end

  # @return [Sequel::SQL::CaseExpression] that counts only when it failed
  def failure
    failed = self.class::FAILED
    Sequel.case({ { column => failed } => failed }, 0)
  end
end

class Pipeline::Step
  DONE    = 0
  WAITING = 1
  FAILED  = 2
  NAMES   = { DONE => "done", WAITING => "waiting", FAILED => "failed" }.freeze
end
