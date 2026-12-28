require "timeout"

# What one reading may fetch, and how long it waits for the source. Everything it
# fetches is in memory until it is stored, and nothing else is read in its thread meanwhile.
class Reading::Budget
  # The source did not answer in time
  class Overdue < StandardError; end

  # How often the minutes of a budget pass until a reading is over in any case: once for the
  # listing, once for the documents, and once for the last of these
  TIMES = 3

  # @param minutes [Numeric]
  # @param megabytes [Integer] of text
  # @param clock [#call] seconds that only go on
  def initialize(minutes:, megabytes:, clock: -> { Process.clock_gettime(Process::CLOCK_MONOTONIC) })
    @clock   = clock
    @seconds = minutes * 60
    @until   = clock.call + @seconds
    @left    = megabytes * 1_000_000
  end

  # Waits for a document. When it takes too long, the time for all others is over too.
  #
  # @yieldreturn [Htmseek::Document]
  # @return [Htmseek::Document]
  # @raise [Overdue]
  def fetch(&)
    given  = wait(@until + @seconds - @clock.call, "It did not answer in time", &)
    @left -= given.text.to_s.bytesize if given.is_a?(Htmseek::Document)
    given
  end

  # Waits for what the source lists
  #
  # @raise [Htmseek::Unavailable]
  def listing(&)
    wait(@seconds, "The source did not say within #{(@seconds / 60.0).ceil} minutes what it has", &)
  rescue Overdue => e
    raise Htmseek::Unavailable, e.message
  end

  # @return [Boolean] whether nothing more is to be fetched. Before the first document it is not, however large that will be
  def spent? = !@left.positive? || @clock.call >= @until

  private
    # Ruby can interrupt a thread that sleeps or waits for the network. One that hangs in a call of the
    # system, as for a file of a server that went away, it cannot: see Reading::Hanging.
    #
    # @param seconds [Numeric]
    # @param reason [String]
    def wait(seconds, reason, &)
      over = @clock.call + seconds
      Timeout.timeout(seconds, &)
    rescue Timeout::Error => e # the source may have one of its own
      raise @clock.call < over ? e : Overdue.new(reason)
    end
end
