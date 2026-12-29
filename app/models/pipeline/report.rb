# How the documents of a collection get on just now, for the pages of its sources:
# the steps, what goes on, and how long it will take
class Pipeline::Report
  QUEUES = %w[import htm readings feeds solid_queue_recurring].freeze
  RECENT = 20 # documents that the time each takes is measured on

  delegate :counts, :steps, :counts_by_source, :steps_by_source, :states, :waiting_for, to: :@pipeline

  # @param collection [Collection]
  def initialize(collection)
    @collection = collection
    @pipeline   = Pipeline.new(collection)
  end

  def queue      = @queue ||= ImportQueue.current
  def importable = @importable ||= documents.importable.count
  def reading    = @reading ||= Reading.going_on.where(source_id: @collection.sources_dataset.select(:id)).count

  # @return [Hash{Integer => Integer}] see Pipeline::Twins
  def twins = @twins ||= Pipeline::Twins.new(@collection).by_source

  # @return [Integer] documents on which there is something to do, without those that only paused sources have
  def under_way = @under_way ||= counts["waiting"] - (documents.live.waiting.count - importable)

  # Whether the page has something new to show soon
  def busy? = reading.positive? || (under_way.positive? && !queue.held?)

  # Whether anybody is there to do the work
  def running? = workers.any?

  # @return [Array<String>] queues that no worker takes, as when config/queue.yml is an older one
  def unserved = QUEUES.reject { |queue| workers.any? { File.fnmatch?(it, queue) } }

  # @return [Float, nil] seconds between one document that is done and the next, the median of the last ones
  def pace = @pace ||= median(gaps)

  # @return [Float, nil] seconds until all that waits is done
  def left = (pace * under_way if pace && under_way.positive?)

  private
    def documents = @collection.documents_dataset

    # @return [Array<String>] names of queues, such as "htm" or "*", of the workers that were heard from
    def workers
      @workers ||= SolidQueue::Process.where(kind: "Worker", last_heartbeat_at: 5.minutes.ago..).flat_map { it.metadata["queues"].to_s.split(",") }
    end

    # @return [Array<Float>]
    def gaps
      documents.exclude(imported_at: nil).reverse(:imported_at).limit(RECENT + 1).select_map(:imported_at).each_cons(2).map { |later, before| later - before }
    end

    # @return [Float, nil]
    def median(times) = times.sort[times.size / 2]
end
