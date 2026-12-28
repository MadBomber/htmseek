# What is remembered of a key that a source listed and that brought no document, see Htmseek::Reading::Refused
class Refusal < HtmseekRecord
  many_to_one :source

  FIELDS = Htmseek::Reading::Refused.members.freeze

  dataset_module do
    # The last ones first
    def newest = order(Sequel.desc(:updated_at), :key)
    def lost   = where(what: Htmseek::Reading::Refused::LOST)
  end

  # Writes down several, in the place of what was remembered of their keys
  #
  # @param source_id [Integer]
  # @param refused [Array<Htmseek::Reading::Refused>]
  # @param asked_with [String, nil] see Source#asks_with; nil: that is not known
  # @return [void]
  def self.note(source_id, refused, asked_with: nil, now: Time.current)
    rows  = refused.map { { source_id:, **it.to_h, asked_with:, created_at: now, updated_at: now } }
    fresh = (FIELDS - %i[key] + %i[asked_with updated_at]).to_h { [ it, Sequel[:excluded][it] ] }
    dataset.insert_conflict(target: %i[source_id key], update: fresh).multi_insert(rows)
  end

  # @param asked_with [String] as it would be asked for now: with others than then, nobody has to wait any more
  # @param now [Time]
  # @return [Htmseek::Reading::Refused]
  def to_value(asked_with, now)
    refused = Htmseek::Reading::Refused.new(**values.slice(*FIELDS))
    [ nil, asked_with ].include?(self.asked_with) ? refused : refused.ended(now)
  end
end
