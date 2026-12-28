# Once a day, and some minutes after the jobs were started: asks for the steps that
# got lost, and lets go of documents that nobody works on any more
class SweepJob < ApplicationJob
  queue_as :feeds

  STALE = 1.hour # storing a document takes moments

  def perform
    Document.release_interrupted(before: STALE.ago)
    queued = QueuedSteps.all
    Collection.order(:id).all.each { sweep(it, queued) }
  end

  private
    # What goes wrong with one collection stays with it
    def sweep(collection, queued)
      name  = collection.name
      asked = Htmseek::Memory::Sweep.new(collection, queued).call
      logger.warn "#{name}: asked again for #{asked} steps that were lost or given up" if asked.positive?
    rescue StandardError => e
      logger.error "The sweep of #{name}: #{ErrorReport.new(e).summary}"
    end
end
