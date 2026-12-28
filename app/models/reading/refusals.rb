# What a source listed and brought no document: what was remembered of it when a
# reading began, and what is when it ends
class Reading::Refusals
  SLICE = 1_000 # keys in one statement

  # @param source [Source]
  # @param now [Time]
  def initialize(source, now: Time.current)
    @source = source
    @now    = now
  end

  # @return [Array<Htmseek::Reading::Refused>]
  def all = known.values

  # @param troubles [Hash{Htmseek::Entry => Array(String, String)}] what came instead of a document, and why
  # @param keeps [Reading::Refusals::Keeps] says what else stays
  # @return [void]
  def settle(troubles, keeps)
    noted = troubles.map { |entry, (what, reason)| Htmseek::Reading::Refused.of(entry, what, reason, before: known[entry.key], now: @now) }
    Refusal.note(@source.id, noted - all)
    over = known.except(*noted.map(&:key)).reject { |_, refused| keeps.keep?(refused, @now) }.keys
    over.each_slice(SLICE) { @source.refusals_dataset.where(key: it).delete }
  end

  private
    # @return [Hash{String => Htmseek::Reading::Refused}]
    def known = @known ||= @source.refusals_dataset.all.to_h { [ it.key, it.to_value ] }
end
