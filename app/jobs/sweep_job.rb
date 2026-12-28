# Once a day, and some minutes after the jobs were started: asks for the steps that
# got lost, and lets go of documents that nobody works on any more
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
    rescue StandardError => e
      self.trouble ||= e
      logger.error "The sweep of #{name}: #{ErrorReport.new(e).summary}"
    end
end
