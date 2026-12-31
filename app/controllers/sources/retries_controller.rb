# Does the steps that failed with documents of a source again
class Sources::RetriesController < Sources::BaseController
  def create
    again = Pipeline::Failures.new(collection, source.listed_documents).retry
    go_back "#{helpers.pluralize(again, "document")} will be tried again."
  end
end
