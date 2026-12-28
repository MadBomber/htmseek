# The same while there is no collection
class JobBoard::NoDocuments
  def report   = nil
  def failures = nil
  def steps    = []
  def errors   = []
  def answers  = { waiting: 0, failed: 0 }
end
