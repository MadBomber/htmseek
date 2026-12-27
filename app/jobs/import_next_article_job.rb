# Imports the next article that waits, then asks for the one after it. The queue
# has one thread (config/queue.yml), so the models work on one article at a time,
# and a feed that is paused stops after the article at work.
class ImportNextArticleJob < ApplicationJob
  queue_as :import

  TRIES = 3 # of an article that fails for a reason that may pass
  EVERY = 10 # the web server reads the memory again after so many articles

  def perform
    return if ImportQueue.current.held?

    PubmedImport.check_models! if Article.importable.exists?
    article = Article.claim or return
    ImportQueue.clear # the models answer
    import(article)
    Article.importable.exists? ? self.class.perform_later : ask_pubmed_for_more
  rescue Atlas::Crew::Model::Unreachable => e
    ImportQueue.hold(e.message)
  end

  private
    # What the feed does not have
    def ask_pubmed_for_more = [ AddAffiliationsJob, TagWithMeshJob ].each(&:perform_later)

    def import(article)
      article.increment!(:attempts)
      article.imported!(PubmedImport.new(article).call)
      ImportQueue.changed! if (article.id % EVERY).zero? || Article.importable.none?
    rescue StandardError => e
      settle(article, e)
    end

    def settle(article, error)
      passing = error.is_a?(PubmedImport::Unfinished) || HTM::Jobs::Failure.temporary?(error)
      logger.error "Import of PMID #{article.pmid}: #{error.class}: #{error.message}"
      passing && article.attempts < TRIES ? article.put_back(error.message) : article.fail_with("#{error.class.name.demodulize}: #{error.message}")
      ImportQueue.hold(error.message) if HTM::Jobs::Failure.outage?(error)
      ImportQueue.changed! if Article.importable.none?
    end
end
