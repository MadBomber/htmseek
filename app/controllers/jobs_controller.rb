# What is being done in the background
class JobsController < ApplicationController
  include OneCollection

  def index
    @board = JobBoard.new(set_collection, span: params[:span], mark: params[:mark])
    @all   = Collection.open_to(Current.user).by_name.all
    @hanging = Reading::Hanging.all
  end
end
