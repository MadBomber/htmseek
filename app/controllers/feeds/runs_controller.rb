# Reads a feed now
class Feeds::RunsController < ApplicationController
  def create
    feed = Feed.find(params[:feed_id])
    feed.check(trigger: "manual")
    redirect_back_or_to feed, notice: "#{feed.name} is being read.", status: :see_other
  end
end
