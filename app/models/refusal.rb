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
  # @return [void]
  def self.note(source_id, refused, now: Time.current)
    rows  = refused.map { { source_id:, **it.to_h, created_at: now, updated_at: now } }
    fresh = (FIELDS - %i[key] + %i[updated_at]).to_h { [ it, Sequel[:excluded][it] ] }
    dataset.insert_conflict(target: %i[source_id key], update: fresh).multi_insert(rows)
  end

  # @return [Htmseek::Reading::Refused]
  def to_value = Htmseek::Reading::Refused.new(**values.slice(*FIELDS))
end
