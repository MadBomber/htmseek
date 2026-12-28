# Reads one feed and puts its new articles in the queue
class CheckFeedJob < ApplicationJob
  queue_as :feeds
  discard_on ActiveJob::DeserializationError # the feed was removed

  PROBLEMS = [ OpenURI::HTTPError, SocketError, SystemCallError, Timeout::Error, OpenSSL::SSL::SSLError, IOError, REXML::ParseException ].freeze

  def perform(run)
    run.update!(state: "running", started_at: Time.current)
    run.take(PubmedFeed.parse(PubmedFeed.fetch(run.feed.url)))
    ImportNextArticleJob.perform_later if run.added.positive?
  rescue *PROBLEMS => e
    run.fail_with("PubMed could not be read: #{ErrorReport.new(e).first_line}")
  rescue StandardError => e
    run.fail_with(ErrorReport.new(e).summary)
    raise
  end
end
