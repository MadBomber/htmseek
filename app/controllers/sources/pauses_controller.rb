# Pauses a source, and lets it go on
class Sources::PausesController < Sources::BaseController
  def create
    source.pause
    go_back "#{source.name} is paused. A document at work is finished first."
  end

  def destroy
    source.resume
    go_back "#{source.name} goes on."
  end
end
