# Every minute: reads the feeds that are due, and goes on importing if articles
# wait and nobody works on them, as after a restart or when the models were away
class TickJob < ApplicationJob
  queue_as :feeds

  def perform
    Feed.due.find_each(&:check)
    ImportNextArticleJob.perform_later if Article.importable.exists? && Article.importing.none? && !ImportQueue.current.held?
  end
end
