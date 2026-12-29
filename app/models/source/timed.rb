# When a source is read
module Source::Timed
  # @return [Source::Intervals] that its kind may have
  def intervals = Source::Intervals.new(plugin&.about)

  # @return [Hash{String => Integer}] name => minutes
  def interval_choices = intervals.choices(initial_value(:every_minutes)&.then { it if it.is_a?(Integer) })

  # @return [Integer] minutes from one reading to the next. Its plugin may have said since that they are more
  def interval = [ every_minutes, intervals.least ].max

  # @return [String] such as "every day"
  def interval_name = Source::Intervals.name_of(interval)

  # A new one is read as often as its plugin says, unless somebody has said otherwise
  #
  # @return [self]
  def paced
    self.every_minutes ||= intervals.default if new?
    self
  end

  # When a reading took longer than the time to the next, that time begins at its
  # end, or the source would be read without a pause
  #
  # @param now [Time] at which a reading was over
  # @return [void]
  def rest(now = Time.current) = this.where { next_read_at <= now }.update(next_read_at: now + interval.minutes)
end
