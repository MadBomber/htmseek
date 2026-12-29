# What a reading leaves of what was remembered: the keys that it did not ask for
class Reading::Refusals::Keeps
  # @param listed [Array<String>] keys that the source listed
  # @param waiting [Array<String>] those of them that were not asked for
  # @param all_there [Boolean] whether everything was listed, so that nobody waits for any other key
  def initialize(listed:, waiting:, all_there:)
    @listed    = listed.to_set
    @waiting   = waiting.to_set
    @all_there = all_there
  end

  # @param refused [Htmseek::Reading::Refused]
  # @param now [Time]
  # @return [Boolean]
  def keep?(refused, now)
    key = refused.key
    @listed.include?(key) ? @waiting.include?(key) : !(@all_there || forgotten?(refused.next_try_at, now))
  end

  private
    # @return [Boolean] whether it could be asked for long since, and was never listed again
    def forgotten?(next_try_at, now) = next_try_at.nil? || next_try_at < now - Htmseek::Reading::Refused::LONGEST
end
