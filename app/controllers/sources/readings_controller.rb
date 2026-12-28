# Reads a source now
class Sources::ReadingsController < Sources::BaseController
  def create
    source.check(trigger: "manual")
    go_back "#{source.name} is being read."
  end
end
