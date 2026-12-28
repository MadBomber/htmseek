# The dashboard of the RSS feeds
class FeedsController < ApplicationController
  before_action :set_feed, only: %i[show edit update destroy]

  def index
    @feeds  = Feed.includes(:runs).order(:name)
    @counts = FeedArticle.joins(:article).group(:feed_id, "articles.state").count
    @queue  = QueueReport.new
    @latest = Article.where.not(state: "waiting").order(updated_at: :desc).limit(6)
  end

  def show
    articles  = @feed.articles
    @runs     = @feed.runs.order(id: :desc).limit(15)
    @failed   = articles.failed.order(:id).limit(50)
    @articles = articles.order(published_on: :desc, id: :desc)
    @queue    = QueueReport.new
  end

  def new  = @feed = Feed.new
  def edit = nil

  def create
    @feed = Feed.new(feed_params)
    if @feed.save
      @feed.check(trigger: "manual")
      redirect_to @feed, notice: "#{@feed.name} was added and is being read."
    else
      render :new, status: :unprocessable_content
    end
  end

  def update
    if @feed.update(feed_params)
      redirect_to @feed, notice: "Saved."
    else
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    @feed.remove
    redirect_to feeds_path, notice: "#{@feed.name} was removed. Its articles stay in the atlas.", status: :see_other
  end

  private
    def set_feed    = @feed = Feed.find(params[:id])
    def feed_params = params.expect(feed: %i[name url interval_hours article_limit])
end
