# How the documents of a collection get on just now, for the pages of its sources:
# the steps, what goes on, and how long it will take
class Pipeline::Report
  QUEUES = %w[import htm readings feeds solid_queue_recurring].freeze
  ENOUGH = 20  # finished pieces below which nothing is said about the time
  LATELY = 300 # runs of slow steps that the time of a piece is taken from
  SLOW   = Htmseek::Memory::Steps::SLOW_STEPS.map(&:to_s).freeze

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

  # @return [Integer] pieces that the models have still to work on. Of a document that is not stored yet
  #   nobody knows them: as many as its length makes likely.
  def pieces_left = @pieces_left ||= Htmseek::Memory::Backlog.new(@collection).pieces_waiting + pieces_to_come

  # @return [Float, nil] seconds of the models that a piece took lately in this collection, the median of
  #   those that are finished; nil while fewer than ENOUGH are. No model is asked.
  def pace = @pace ||= (median(taken) if taken.size >= ENOUGH)

  # @return [Float, nil] seconds until all that waits is done, were the models busy with this collection alone
  def left = (pace * pieces_left / ImportQueue.htm_threads if pace && pieces_left.positive?)

  private
    def documents = @collection.documents_dataset

    # @return [Array<String>] names of queues, such as "htm" or "*", of the workers that were heard from
    def workers
      @workers ||= SolidQueue::Process.where(kind: "Worker", last_heartbeat_at: 5.minutes.ago..).flat_map { it.metadata["queues"].to_s.split(",") }
    end

    # @return [Array<Float>] of each piece whose slow steps were all done lately the seconds they took together
    def taken
      @taken ||= slow_runs.each_with_object(Hash.new { |all, node| all[node] = {} }) do |(step, about, seconds), pieces|
        about.to_h.fetch("nodes", []).each { pieces[it][step] ||= seconds }
      end.values.select { it.size == SLOW.size }.map { it.values.sum }
    end

    # @return [Array<Array(String, Hash, Float)>] step, what it was about and seconds, the newest first
    def slow_runs
      Run.where(collection_id: @collection.id, outcome: "done", step: SLOW).reverse(:finished_at).limit(LATELY).select_map(%i[step about seconds])
    end

    # @return [Integer] pieces that the documents which wait to be stored will come to
    def pieces_to_come
      whole = Htmseek::Settings.get("core", "whole_up_to")
      chars = Sequel.function(:length, :text)
      cut   = Sequel.function(:ceil, chars / Sequel.cast(HTM.config.chunking.chunk_size, Float))
      texts = Version.ahead.where(document_id: documents.importable.select(Document::ID))
      texts.sum(Sequel.case([ [ chars <= whole, 1 ] ], cut)).to_i
    end

    # @return [Float, nil]
    def median(times) = times.sort[times.size / 2]
end
