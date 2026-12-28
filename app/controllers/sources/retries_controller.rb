# Tries the failed documents of a source again
class Sources::RetriesController < Sources::BaseController
  def create
    failed = source.documents_dataset.failed.all.each(&:retry)
    ImportNextDocumentJob.perform_later
    go_back "#{helpers.pluralize(failed.size, "document")} will be tried again."
  end
end
