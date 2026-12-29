# What a source listed and brought no document: what was remembered of it when a
# reading began, and what is when it ends
class Reading::Refusals
  SLICE = 1_000 # keys in one statement

  # @param source [Source]
  # @param asked_with [String] see Source#asks_with
  # @param now [Time]
  def initialize(source, asked_with, now: Time.current)
    @source     = source
    @asked_with = asked_with
    @now        = now
  end

  # @return [Array<Htmseek::Reading::Refused>]
  def all = known.values

  # @return [Array<String>] keys of those that were gone when they were asked for last
  def lost = known.select { |_, refused| refused.lost? }.keys

  # @param troubles [Hash{Htmseek::Entry => Array(String, String)}] what came instead of a document, and why
  # @param keeps [Reading::Refusals::Keeps] says what else stays
  # @return [void]
  def settle(troubles, keeps)
    noted = note(troubles)
    over = known.except(*noted.map(&:key)).reject { |_, refused| keeps.keep?(refused, @now) }.keys
    over.each_slice(SLICE) { @source.refusals_dataset.where(key: it).delete }
  end

  # Writes down what came instead of documents, as soon as it is known: a reading that breaks off later has asked for them all the same
  #
  # @param troubles [Hash{Htmseek::Entry => Array(String, String)}]
  # @return [Array<Htmseek::Reading::Refused>]
  def note(troubles)
    noted = troubles.map { |entry, (what, reason)| Htmseek::Reading::Refused.of(entry, what, reason, before: known[entry.key], now: @now) }
    Refusal.note(@source.id, noted - all, asked_with: @asked_with)
    noted
  end

  private
    # @return [Hash{String => Htmseek::Reading::Refused}]
    def known = @known ||= @source.refusals_dataset.all.to_h { [ it.key, it.to_value(@asked_with, @now) ] }
end
