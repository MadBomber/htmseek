# Reads one source and puts its new documents in the queue
class CheckFeedJob < CollectionJob
  queue_as :feeds

  # @param _collection_id [Integer]
  # @param reading_id [Integer]
  def perform(_collection_id, reading_id)
    reading = Reading[reading_id] or return # the source was removed
    read(reading)
  rescue Htmseek::Unavailable => e
    reading.fail_with(e.message)
  rescue StandardError => e
    reading&.fail_with(ErrorReport.new(e).summary)
    raise
  end

  private
    def read(reading)
      reading.update(state: "running")
      reader = reading.source.reader
      reading.take(reader.list, reader:)
      ImportNextArticleJob.perform_later if reading.added.positive?
    end
end
