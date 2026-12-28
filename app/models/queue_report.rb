# How the import is doing, for the dashboard
class QueueReport
  RECENT = 20 # imports the time an article takes is measured on

  def counts     = @counts ||= Article.states.keys.index_with(0).merge(Article.group(:state).count)
  def working_on = @working_on ||= Article.importing.first
  def state      = @state ||= ImportQueue.current
  def importable = @importable ||= Article.importable.count
  def reading    = @reading ||= FeedRun.open.count

  # Whether the page has something new to show soon
  def busy? = working_on.present? || reading.positive? || (importable.positive? && !state.held?)

  # Whether a process is there to do the work
  def running? = @running ||= SolidQueue::Process.where(last_heartbeat_at: 5.minutes.ago..).exists?

  # @return [Float, nil] seconds an article takes, the median of the last ones
  def pace
    @pace ||= median(Article.imported.where.not(started_at: nil).order(imported_at: :desc).limit(RECENT).pluck(:started_at, :imported_at).map { _2 - _1 })
  end

  # @return [Float, nil] seconds until all that waits is imported
  def left = (pace * importable if pace && importable.positive?)

  private
    # @return [Float, nil]
    def median(times) = times.sort[times.size / 2]
end
