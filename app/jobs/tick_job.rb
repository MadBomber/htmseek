# Every minute, give up readings whose job never came, read the sources that
# are due and resume interrupted imports and confirmed losses.
class TickJob < ApplicationJob
  queue_as :feeds

  def perform
    ImportQueue.align # first, as a source that cannot be checked must not keep HTM's jobs waiting
    Reading.release_lost
    Reading.release_overdue
    Source.due.all.each(&:check_in_turn)
    ImportNextDocumentJob.perform_later if import_stands_still?
    Reading.resume_losses
  end

  private
    def import_stands_still? = !Document.importable.empty? && Document.being_stored.empty? && !ImportQueue.current.held?
end
