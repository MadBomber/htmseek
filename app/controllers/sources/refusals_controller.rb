# Lets a source be asked again for everything that brought no document
class Sources::RefusalsController < Sources::BaseController
  def destroy
    source.refusals_dataset.delete
    go_back "#{source.name} #{source.check(trigger: "manual") ? "is being read, and asked for them again" : "cannot be read: its plugin is not installed"}."
  end
end
