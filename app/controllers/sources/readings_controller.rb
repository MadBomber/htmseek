# Reads a source now
class Sources::ReadingsController < Sources::BaseController
  def create
    reading = source.check(trigger: "manual")
    go_back "#{source.name} #{reading ? "is being read" : "cannot be read: its plugin is not installed"}."
  end
end
