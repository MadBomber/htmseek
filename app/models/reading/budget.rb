# What one reading may fetch. Everything it fetches is in memory until it is stored,
# and nothing else is read in its thread meanwhile.
class Reading::Budget
  # @param minutes [Integer]
  # @param megabytes [Integer] of text
  # @param clock [#call] seconds that only go on
  def initialize(minutes:, megabytes:, clock: -> { Process.clock_gettime(Process::CLOCK_MONOTONIC) })
    @clock = clock
    @until = clock.call + (minutes * 60)
    @left  = megabytes * 1_000_000
  end

  # @param given [Htmseek::Document]
  # @return [Htmseek::Document] the same
  def spend(given)
    @left -= given.text.to_s.bytesize
    given
  end

  # @return [Boolean] whether nothing more is to be fetched. Before the first document it is not, however large that will be
  def spent? = !@left.positive? || @clock.call >= @until
end
