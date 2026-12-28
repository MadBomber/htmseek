# Why a document could not be put into the memory, and what follows from it
class ImportProblem < ErrorReport
  # Whether another try may do it
  def passing? = HTM::Jobs::Failure.temporary?(error)

  # No document is tried for a while when the database does not answer
  def hold_queue
    ImportQueue.hold(message) if HTM::Jobs::Failure.outage?(error)
  end
end
