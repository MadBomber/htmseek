# The time that is looked at, cut into hours or days of the server's clock
Run::Span = Data.define(:name, :now) do
  # @param name [String, nil] what an address asks for
  # @return [Run::Span] the last 24 hours unless it is one of NAMES
  def self.of(name, now: Time.now) = new(name: self::NAMES.include?(name) ? name : self::NAMES.first, now: now.to_time.getlocal)

  def days? = name == "7d"

  # @return [Array<Time>] when each hour or day of it begins; the last is not over
  def starts
    return 6.downto(0).map { (now.to_date - it).to_time } if days?

    hour = now.beginning_of_hour
    23.downto(0).map { hour - (it * 3600) }
  end

  def first = starts.first

  # @param wanted [String] see #key
  # @return [Range<Time>, nil] nil for a time that is not in it
  def times(wanted)
    all = [ *starts, Time.at(now + 86_400) ].each_cons(2).to_h { |start, stop| [ key(start), start...stop ] }
    all[wanted]
  end

  # @param start [Time] one of .starts
  # @return [String] what an address calls it
  def key(start) = start.strftime(days? ? "%F" : "%FT%H")

  # @param start [Time]
  # @return [String]
  def label(start) = start.strftime(days? ? "%b %-d" : "%H:00")
end

class Run::Span
  NAMES = %w[24h 7d].freeze
end
