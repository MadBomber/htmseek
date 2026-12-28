# How many documents of a list one reading takes
class Reading::Arrivals::Places
  # @param entries [Array<Htmseek::Entry>]
  # @param limit [Integer, nil] nil: all
  def initialize(entries, limit)
    @keys = entries.map(&:key).to_set
    @left = [ limit, @keys.size ].compact.min
  end

  # @return [Boolean] whether it is one of them, and there is no place for it
  def full_for?(entry) = !@left.positive? && @keys.include?(entry.key)

  # @param entry [Htmseek::Entry] whose document has arrived
  def take(entry) = @keys.include?(entry.key) && @left -= 1
end
