# That a source has a document. Several may have the same.
class Listing < HtmseekRecord
  many_to_one :source
  many_to_one :document

  # Writes down that a source lists documents now
  #
  # @param source_id [Integer]
  # @param stamps [Hash{Integer => String, nil}] document id => the stamp it has there
  # @param notes [Hash{Integer => Object, nil}] document id => what the source wants to be told the next time; nil
  #   says nothing about the one before
  # @return [void]
  def self.note(source_id, stamps, notes: {}, now: Time.current)
    rows = stamps.map { |document_id, stamp| { source_id:, document_id:, stamp:, note: json(notes[document_id]), last_seen_at: now, created_at: now } }
    seen = %i[stamp last_seen_at].to_h { [ it, Sequel[:excluded][it] ] }
    note = Sequel.function(:coalesce, Sequel[:excluded][:note], Sequel[table_name][:note])
    dataset.insert_conflict(target: %i[source_id document_id], update: { **seen, note:, gone_at: nil }).multi_insert(rows)
  end

  # Writes down what one document has there now, when it was asked for
  #
  # @param stamp [String, nil]
  # @param note [Object, nil]
  # @param fetched [Boolean] whether the document itself came: then its note is as given, also none, or an
  #   ETag of the text before would stay beside the new stamp. Else no note leaves the one before
  # @return [void]
  def self.stamp(source_id, document_id, stamp, note = nil, fetched: false)
    where(source_id:, document_id:).update(stamp:, **(note.nil? && !fetched ? {} : { note: json(note) }))
  end

  # @param note [Object, nil] a plain JSON value, see Htmseek::Note
  # @return [Sequel::SQL::Cast, nil]
  def self.json(note) = note.nil? ? nil : Sequel.cast(JSON.generate(note), :jsonb)

  # @param source_id [Integer]
  # @return [Hash{String => Htmseek::KnownEntry}] key => what is written down about it: all that the source has listed, also what is gone
  def self.known(source_id)
    columns = [ Sequel[:htmseek_documents][:key], :stamp, Sequel.cast(:note, String).as(:note), :asked_at, :gone_at ]
    where(source_id:).join(:htmseek_documents, id: :document_id).select_map(columns).to_h do |key, stamp, note, asked_at, gone_at|
      [ key, Htmseek::KnownEntry.new(stamp:, note: note && JSON.parse(note), asked_at:, gone: !gone_at.nil?) ]
    end
  end
end
