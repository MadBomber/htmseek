# How the import is doing, for all collections. There is one row, as the jobs and the web server are
# different processes and must agree about it.
class ImportQueue < ApplicationRecord
  def self.current = first || create!

  # @return [ActiveSupport::Duration] between two tries when the models do not answer
  def self.pause = Htmseek::Settings.get("core", "import_pause_minutes").minutes

  # The database or the models do not answer: until then no document is taken, and HTM's jobs
  # wait as well, as each is tried a few times only
  def self.hold(message)
    current.update!(trouble: message.to_s.truncate(300), retry_at: pause.from_now)
    steps.pause
  end

  def self.clear
    go_on
    current.update!(trouble: nil)
  end

  # Has HTM's jobs done again when the time is over
  def self.go_on
    queue = current
    return if queue.retry_at.nil?

    steps.resume
    queue.update!(retry_at: nil)
  end

  # Holds the queue when a model does not answer, and forgets the trouble when all do. For after each job.
  def self.look
    queue = current
    return if queue.held?

    trouble = Htmseek::Memory::Breakers.trouble
    if trouble then hold(trouble)
    elsif queue.trouble && Htmseek::Memory::Breakers.quiet? then clear
    end
  end

  # @return [SolidQueue::Queue] with HTM's jobs
  def self.steps = SolidQueue::Queue.find_by_name("htm")

  # How many of HTM's jobs are done at once, for config/queue.yml. That is also read where there is no memory yet.
  #
  # @return [Integer]
  def self.htm_threads
    Htmseek::Settings.get("core", "htm_threads")
  rescue Sequel::Error
    Htmseek::Settings.setting("core", "htm_threads").default
  end

  def held?(now = Time.current) = retry_at.present? && retry_at > now
end
