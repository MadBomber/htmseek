# What a piece of code asks HTM's database
module Statements
  # @return [Array<String>] a statement each
  def statements_of
    log    = StringIO.new
    logger = Logger.new(log)
    HTM.db.loggers << logger
    yield
    log.string.lines
  ensure
    HTM.db.loggers.delete(logger)
  end
end
