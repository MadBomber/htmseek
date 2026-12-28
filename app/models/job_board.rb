# What the page Jobs shows. Each thing is asked once.
#
# How far the documents are, and what failed, is of one collection. The queue, what was run, the tasks and
# the processes are the same for all collections, as these share them.
class JobBoard
  attr_reader :collection, :span, :mark

  delegate :steps, :failures, :errors, :answers, :report, to: :@documents

  # @param collection [Collection, nil] nil when there is none yet
  # @param span [String, nil] see Run::Span
  # @param mark [String, nil] what was clicked, see Mark
  def initialize(collection, span: nil, mark: nil)
    @collection = collection
    @documents  = collection ? Documents.new(collection) : NoDocuments.new
    @span       = Run::Span.of(span)
    @mark       = Mark.of(mark, self)
  end

  def now    = @now ||= Now.new
  def tasks  = @tasks ||= Tasks.new.all
  def queue  = @queue ||= ImportQueue.current
  def titles = @titles ||= Pipeline::Titles.new

  # @return [Behind, nil] nil unless something was clicked
  def behind = @behind ||= mark&.behind(self)

  # @return [Hash{Time => Hash{String => Integer}}] see Run.by_time
  def runs = @runs ||= Run.by_time(span)

  # @return [Integer] how many runs came to that
  def came_to(outcome) = runs.values.sum { it.fetch(outcome, 0) }

  # @return [Time, nil] since when runs are written down, when that is later than the span begins
  def since = Run.since.then { it if it.nil? || it > span.first }

  # @return [Array<Array(String, Float)>] title of a step and seconds, in the order of the steps
  def times
    found = Run.median_by_step(span)
    order = steps.map(&:name)
    found.sort_by.with_index { |(step, _), at| [ order.index(step) || order.size, at ] }.map { |step, seconds| [ titles[step], seconds ] }
  end

  # Whether the page has something new to show soon
  def busy? = report&.busy? || now.running.positive?
end
