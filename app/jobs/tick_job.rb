# Every minute: gives up readings whose job never came, reads the sources that
# are due, and goes on importing if documents wait and nobody works on them, as
# after a restart or when the models were away
class TickJob < ApplicationJob
  queue_as :feeds

  def perform
    ImportQueue.align # first, as a source that cannot be checked must not keep HTM's jobs waiting
    Reading.release_lost
    Reading.release_overdue
    Source.due.all.each(&:check_in_turn)
    ImportNextDocumentJob.perform_later if import_stands_still?
  end

  private
    def import_stands_still? = !Document.importable.empty? && Document.being_stored.empty? && !ImportQueue.current.held?
end
