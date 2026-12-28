# How the import is doing, for all collections. There is one row, as the jobs and the web server are
# different processes and must agree about it.
class ImportQueue < ApplicationRecord
  def self.current = first || create!

  # @return [ActiveSupport::Duration] between two tries when the models do not answer
  def self.pause = Htmseek::Settings.get("core", "import_pause_minutes").minutes

  # The models do not answer: no document is tried until then
  def self.hold(message) = current.update!(trouble: message.to_s.truncate(300), retry_at: pause.from_now)
  def self.clear         = current.update!(trouble: nil, retry_at: nil)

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
