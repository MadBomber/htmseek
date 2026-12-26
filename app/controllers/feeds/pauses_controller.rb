class Feeds::PausesController < ApplicationController
  before_action { @feed = Feed.find(params[:feed_id]) }

  def create
    @feed.pause
    redirect_back_or_to @feed, notice: "#{@feed.name} is paused. An article at work is finished first.", status: :see_other
  end

  def destroy
    @feed.resume
    redirect_back_or_to @feed, notice: "#{@feed.name} goes on.", status: :see_other
  end
end
