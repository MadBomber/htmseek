# What failed with an error
class JobBoard::Behind::Error < JobBoard::Behind
  def total     = failures.size
  def rows      = @rows ||= failed(failures)
  def all_again = ({ error: value } if total.positive?)

  private
    def failures = @failures ||= board.failures.where(error: value)
end
