# Tries the failed articles of a feed again
class Feeds::RetriesController < ApplicationController
  def create
    feed   = Feed.find(params[:feed_id])
    failed = feed.articles.failed.to_a.each(&:retry)
    ImportNextArticleJob.perform_later
    redirect_back_or_to feed, notice: "#{helpers.pluralize(failed.size, "article")} will be tried again.", status: :see_other
  end
end
