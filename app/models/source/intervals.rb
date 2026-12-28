# How often a kind of source may be read. Everything is in minutes.
class Source::Intervals
  LEAST = 5 # whatever a plugin says
  USUAL = [ 5, 15, 30, 60, 3 * 60, 6 * 60, 12 * 60, 24 * 60, 3 * 24 * 60, 7 * 24 * 60 ].freeze
  UNITS = { "week" => 7 * 24 * 60, "day" => 24 * 60, "hour" => 60, "minute" => 1 }.freeze

  # @param minutes [Integer]
  # @return [String] such as "every day" or "every 5 minutes"
  def self.name_of(minutes)
    unit, size = UNITS.find { |_, length| (minutes % length).zero? }
    count      = minutes / size
    count == 1 ? "every #{unit}" : "every #{count} #{unit}s"
  end

  # @param about [Htmseek::SourceInfo, nil] nil: its plugin is not installed
  def initialize(about) = @about = about

  # @return [Integer] the shortest there is
  def least = [ minutes(@about&.shortest), LEAST ].max

  # @return [Integer] of a new source: what its plugin says, or the shortest where that is longer
  def default = [ minutes(@about&.every), least ].max

  # @param held [Integer, nil] what a source has already, so that it can stay
  # @return [Hash{String => Integer}] name => minutes, the shortest first
  def choices(held = nil)
    [ *USUAL, default, *held ].select { it >= least }.uniq.sort.to_h { [ self.class.name_of(it), it ] }
  end

  private
    # @param hours [Numeric, nil]
    # @return [Integer]
    def minutes(hours) = (hours.to_r * 60).ceil
end
