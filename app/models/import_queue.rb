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

  # A person has all work of the models wait, over every restart, until somebody lets it go on. What
  # is at work is finished. Nothing that a model does or a job writes down here ends it.
  #
  # @param person [User]
  def self.hold_for(person)
    current.update!(held_by: person.email_address)
    steps.pause
  end

  # For work of the models that is no job: the crew and the caretakers ask before each. Visitors read it as well,
  # so it does not say who.
  #
  # @return [String, nil] nil: no person holds it
  def self.refusal = ("An administrator holds the work of the models for now. Try again later." if current.held_by.present?)

  # Takes back .hold_for. When a model does not answer, it still holds the queue.
  def self.release
    current.update!(held_by: nil)
    align
  end

  def self.clear
    current.update!(trouble: nil, retry_at: nil)
    align
  end

  # Has HTM's jobs wait while the queue is held, and only then. The two are written down in different databases, so
  # what one of two processes undid is put right here (TickJob). A queue that is paused otherwise goes on.
  def self.align = current.held? ? steps.pause : steps.resume

  # Holds the queue when a model does not answer, and forgets the trouble when all do. For after each job.
  def self.look
    queue = current
    return if queue.held?

    trouble = Htmseek::Memory::Breakers.trouble
    if trouble then hold(trouble)
    elsif queue.trouble && Htmseek::Memory::Breakers.quiet? then forget_trouble
    end
  end

  # Not when another job holds the queue meanwhile
  def self.forget_trouble
    where(id: current.id, retry_at: [ nil, ..Time.current ]).update_all(trouble: nil, retry_at: nil)
    align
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

  def held?(now = Time.current) = held_by.present? || no_answer?(now)

  # Whether it is held because something does not answer
  def no_answer?(now = Time.current) = retry_at.present? && retry_at > now
end
