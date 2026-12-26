# How the import is doing. There is one row, as the jobs and the web server are
# different processes and must agree about it.
class ImportQueue < ApplicationRecord
  PAUSE = 5.minutes # between two tries when the models do not answer

  def self.current  = first || create!
  def self.revision = pick(:revision).to_i

  # Tells the web server that the memory has changed
  def self.changed! = current.increment!(:revision)

  # The models do not answer: no article is tried until then
  def self.hold(message) = current.update!(trouble: message.to_s.truncate(300), retry_at: PAUSE.from_now)
  def self.clear         = current.update!(trouble: nil, retry_at: nil)

  def held?(now = Time.current) = retry_at.present? && retry_at > now
end
