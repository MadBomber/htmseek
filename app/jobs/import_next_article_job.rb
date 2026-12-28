# Imports the next article that waits, then asks for the one after it. The queue
# has one thread (config/queue.yml), so the models work on one article at a time,
# and a feed that is paused stops after the article at work.
class ImportNextArticleJob < ApplicationJob
  queue_as :import

  TRIES = 3 # of an article that fails for a reason that may pass
  EVERY = 10 # the web server reads the memory again after so many articles

  def perform
    return if ImportQueue.current.held?

    PubmedImport.check_models! if articles_wait?
    article = Article.claim or return
    ImportQueue.clear # the models answer
    import(article)
    articles_wait? ? self.class.perform_later : ask_pubmed_for_more
  rescue Htmseek::Crew::Model::Unreachable => e
    ImportQueue.hold(e.message)
  end

  private
    def articles_wait?    = Article.importable.exists?
    def changed_when_done = (ImportQueue.changed! if Article.importable.none?)

    # What the feed does not have
    def ask_pubmed_for_more = [ AddAffiliationsJob, TagWithMeshJob ].each(&:perform_later)

    def import(article)
      article.import
      (article.id % EVERY).zero? ? ImportQueue.changed! : changed_when_done
    rescue StandardError => e
      settle(article, ImportProblem.new(e))
    end

    # @param problem [ImportProblem]
    def settle(article, problem)
      logger.error "Import of PMID #{article.pmid}: #{problem.summary}"
      article.not_imported(problem, tries: TRIES)
      problem.hold_queue
      changed_when_done
    end
end
