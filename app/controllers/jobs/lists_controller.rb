# The jobs in the queue, one by one
class Jobs::ListsController < ApplicationController
  include OneCollection

  def show
    set_collection
    @list = JobBoard::List.new(state: params[:state], queue: params[:queue], page: params[:page])
  end
end
