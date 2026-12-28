# What the queue has to do just now, for all collections, and who works on it
class JobBoard::Now
  QUIET = 5.minutes # after which a process counts as gone

  # @param now [Time]
  def initialize(now = Time.current) = @now = now

  # @return [Hash{String => Integer}] queue => how many jobs wait in it
  def by_queue = @by_queue ||= SolidQueue::ReadyExecution.group(:queue_name).order(:queue_name).count

  def waiting = by_queue.values.sum
  def running = @running ||= SolidQueue::ClaimedExecution.count

  # Those that wait for a time, as the next try of one that did not work
  def later = @later ||= SolidQueue::ScheduledExecution.count

  # @return [Time, nil] when the next of those is done
  def next_later = @next_later ||= SolidQueue::ScheduledExecution.minimum(:scheduled_at)

  # @return [Time, nil] since when the job waits that waits longest
  def oldest = @oldest ||= SolidQueue::ReadyExecution.minimum(:created_at)

  # @return [Array<SolidQueue::Process>]
  def processes = @processes ||= SolidQueue::Process.order(:kind, :id).to_a

  # @param process [SolidQueue::Process]
  def gone?(process) = process.last_heartbeat_at < @now - QUIET
end
