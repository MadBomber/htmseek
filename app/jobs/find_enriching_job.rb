# Looks in every collection for documents that an enricher has still to do, and
# asks for a job for each batch of them
class FindEnrichingJob < ApplicationJob
  queue_as :feeds

  def perform = Collection.order(:id).all.each { find_in(it) }

  private
    # What goes wrong with one collection stays with it
    def find_in(collection)
      Htmseek::Enriching.all(collection).each { |work| work.take.each { EnrichJob.perform_later(collection.id, work.about.name, it) } }
    rescue StandardError => e
      logger.error "The enrichers of #{collection.name}: #{ErrorReport.new(e).summary}"
    end
end
