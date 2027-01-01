# Reads one source. Its new documents, and new texts of others, are for the import then.
# It has a queue of its own, as a reading may take an hour: the tasks on a schedule do not wait for it.
class ReadSourceJob < CollectionJob
  queue_as :readings

  # Reads the source of a reading that failed once more. The reading itself is over.
  #
  # @param _collection_id [Integer]
  # @param reading_id [Integer]
  # @return [Reading, nil] nil when the source was removed, or its plugin is gone
  def self.anew(_collection_id, reading_id) = Reading[reading_id]&.source&.check(trigger: "manual")

  # @param _collection_id [Integer]
  # @param reading_id [Integer]
  def perform(_collection_id, reading_id)
    reading = Reading[reading_id] or return # the source was removed
    read(reading)
  rescue Htmseek::Unavailable => e
    self.trouble = e
    reading.fail_with(e.message, wait: e.wait)
  rescue StandardError => e
    reading&.fail_with(ErrorReport.new(e).summary)
    raise
  end

  # @return [Hash] see CollectionJob
  def notes = { **super, about: { readings: arguments.last(1) } }

  private
    def read(reading)
      return unless reading.start

      take(reading, reading.source)
    end

    # What it brought before it broke off is there to be imported too
    def take(reading, source)
      reader = source.reader
      reading.take(source.budget.listing { source.check_place || reader.list }, reader:)
    ensure
      ImportNextDocumentJob.perform_later if reading.brought_work?
    end
end
