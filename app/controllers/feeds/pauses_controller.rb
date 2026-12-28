# Pauses a feed, and lets it go on
class Feeds::PausesController < ApplicationController
  def create
    feed.pause
    go_back "#{feed.name} is paused. An article at work is finished first."
  end

  def destroy
    feed.resume
    go_back "#{feed.name} goes on."
  end

  private
    def feed            = @feed ||= Feed.find(params[:feed_id])
    def go_back(notice) = redirect_back_or_to(feed, notice:, status: :see_other)
end
