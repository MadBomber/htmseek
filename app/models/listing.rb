# That a source has a document. Several may have the same.
class Listing < HtmseekRecord
  many_to_one :source
  many_to_one :document

  # @param sources [Array<Source>]
  # @return [Hash{Array(Integer, String) => Integer}] a source's number and a state => how many of its documents are in it
  def self.states_by_source(sources)
    where(source_id: sources.map(&:id)).join(:htmseek_documents, id: :document_id).group_and_count(:source_id, :state).as_hash(%i[source_id state], :count)
  end

  # Writes down that a source lists documents now
  #
  # @param source_id [Integer]
  # @param stamps [Hash{Integer => String, nil}] document id => the stamp it has there
  # @return [void]
  def self.note(source_id, stamps, now: Time.current)
    rows = stamps.map { |document_id, stamp| { source_id:, document_id:, stamp:, last_seen_at: now, created_at: now } }
    seen = %i[stamp last_seen_at].to_h { [ it, Sequel[:excluded][it] ] }
    dataset.insert_conflict(target: %i[source_id document_id], update: { **seen, gone_at: nil }).multi_insert(rows)
  end
end
