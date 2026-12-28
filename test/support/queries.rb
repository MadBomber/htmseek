# Counts the queries of HTM's database, for the tests of pages that must not ask
# once for each thing they list
module Queries
  # What Sequel would log, kept
  class Heard
    attr_reader :lines

    def initialize = @lines = []

    def info(line) = @lines << line
    def debug(_line) = nil
    def warn(_line) = nil
    def error(_line) = nil
  end

  # @return [Array<String>] the SELECTs and writes that the block sent, without what keeps a transaction
  def queries
    heard = Heard.new
    HTM.db.loggers << heard
    yield
    heard.lines.map { it.sub(/\A\([\d.]+s\) /, "") }.grep(/\A(?:SELECT|WITH|INSERT|UPDATE|DELETE)\b/)
  ensure
    HTM.db.loggers.delete(heard)
  end
end
