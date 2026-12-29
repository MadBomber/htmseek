# Once a day, and some minutes after the jobs were started: asks for the steps that
# got lost, lets go of documents that nobody works on any more, and gives the documents
# the tags that their terms say now (Htmseek::Memory::Refiling)
class SweepJob < ApplicationJob
  queue_as :feeds

  STALE = 1.hour # storing a document takes moments

  def perform
    Document.release_interrupted(after: STALE)
    Collection.order(:id).all.each { sweep(it) }
    LeftoverJobs.clear
    Run.clear_old
  end

  private
    # What goes wrong with one collection stays with it
    def sweep(collection)
      name  = collection.name
      asked = Htmseek::Memory::Sweep.new(collection, QueuedSteps.all).call
      logger.warn "#{name}: asked again for #{asked} steps that were lost or given up" if asked.positive?
      filed = Htmseek::Memory::Refiling.new(collection).call
      logger.info "#{name}: wrote the tags of #{filed} documents, which had others than their terms say" if filed.positive?
    rescue StandardError => e
      self.trouble ||= e
      logger.error "The sweep of #{name}: #{ErrorReport.new(e).summary}"
    end
end
