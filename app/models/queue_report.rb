# How the import of a collection's documents is doing, for the pages of its sources
class QueueReport
  RECENT = 20 # imports the time a document takes is measured on
  STATES = %w[waiting importing imported failed].freeze

  # @param collection [Collection]
  def initialize(collection) = @collection = collection

  def counts     = @counts ||= STATES.index_with(0).merge(documents.group_and_count(:state).as_hash(:state, :count))
  def working_on = @working_on ||= documents.importing.order(:id).first
  def state      = @state ||= ImportQueue.current
  def importable = @importable ||= documents.importable.count
  def reading    = @reading ||= Reading.going_on.where(source_id: @collection.sources_dataset.select(:id)).count

  # Whether the page has something new to show soon
  def busy? = working_on.present? || reading.positive? || (importable.positive? && !state.held?)

  # Whether a process is there to do the work
  def running? = @running ||= SolidQueue::Process.where(last_heartbeat_at: 5.minutes.ago..).exists?

  # @return [Float, nil] seconds a document takes, the median of the last ones
  def pace
    @pace ||= median(times)
  end

  # @return [Float, nil] seconds until all that waits is imported
  def left = (pace * importable if pace && importable.positive?)

  private
    def documents = @collection.documents_dataset

    # @return [Array<Float>] seconds that each of the last imports took
    def times
      documents.imported.exclude(started_at: nil).reverse(:imported_at).limit(RECENT).select_map(%i[started_at imported_at]).map { _2 - _1 }
    end

    # @return [Float, nil]
    def median(times) = times.sort[times.size / 2]
end
