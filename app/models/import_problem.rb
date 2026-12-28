# Why an article could not be imported, and what follows from it
class ImportProblem < ErrorReport
  # Whether another try may do it
  def passing? = error.is_a?(PubmedImport::Unfinished) || HTM::Jobs::Failure.temporary?(error)

  # No article is tried for a while when the models do not answer
  def hold_queue
    ImportQueue.hold(message) if HTM::Jobs::Failure.outage?(error)
  end
end
