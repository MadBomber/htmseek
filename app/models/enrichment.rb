# What an enricher has done for a document, or has still to do. A document
# without a row was never looked at. gave is what the enricher said, as
# Htmseek::Enriching::Gift writes it.
class Enrichment < HtmseekRecord
  TRIES = 3 # when something is wrong with the enricher or with what it gave
  PAUSE = 1.hour # until the next

  many_to_one :document

  states :waiting, :done, :failed

  dataset_module do
    # @return [Integer] how many wait from now on
    def ask_again = update(state: "waiting", attempts: 0, error: nil, next_at: nil, done_at: nil, updated_at: Time.current)
  end

  class << self
    # Hands documents to whoever asks first. They are given out again after a
    # while, in case the work was lost.
    #
    # @param enricher [String]
    # @param document_ids [Array<Integer>]
    # @param again_at [Time]
    # @return [Array<Integer>] those that nobody else has
    def claim(enricher, document_ids, again_at:, now: Time.current)
      mine  = Sequel[:htmseek_enrichments]
      next_at = mine[:next_at]
      free  = Sequel.&({ mine[:state] => "waiting" }, Sequel.|({ next_at => nil }, next_at <= now))
      later = Sequel.cast(again_at, :timestamptz)
      dataset.returning(:document_id).insert_conflict(target: %i[document_id enricher], update: { next_at: later }, update_where: free)
             .insert(%i[document_id enricher next_at], Document.where(id: document_ids).select(:id, enricher, later)).map { it[:document_id] }
    end
  end

  # It is tried again, but not for ever
  #
  # @param error [StandardError]
  def failed(error)
    tried = attempts + 1
    update(attempts: tried, state: tried < TRIES ? "waiting" : "failed", error: ErrorReport.new(error).summary.truncate(300), next_at: PAUSE.from_now)
  end
end
