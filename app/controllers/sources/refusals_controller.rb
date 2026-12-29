# Lets a source be asked again for everything that brought no document. Everybody who has signed in may, as
# for "Read now" and "Try them again". What said that it is gone stays: a document that is lost by it comes
# back by itself when it is there again, and a question about such documents is an administrator's to answer.
class Sources::RefusalsController < Sources::BaseController
  def destroy
    source.refusals_dataset.exclude(what: Htmseek::Reading::Refused::LOST).delete
    go_back "#{source.name} #{source.check(trigger: "manual") ? "is being read, and asked for them again" : "cannot be read: its plugin is not installed"}."
  end
end
