# Whether a document is there, or was forgotten and by whom. The word of a person
# stays theirs: a source changes nothing then.
module Document::Standing
  def forgotten? = !forgotten_at.nil?

  # @return [Boolean] whether a person forgot it
  def kept_away? = forgotten? && !forgotten_by.start_with?("source:")

  # @param by [String] an email, or "source:<id>"
  # @return [Boolean] whether it was forgotten
  def give_up(by) = unless_kept_from(by) { update(forgotten_at: Time.current, forgotten_by: by) }

  # @param by [String] as above
  # @return [Boolean] whether it is there again
  def take_back(by) = unless_kept_from(by) { update(forgotten_at: nil, forgotten_by: nil) }

  private
    # Looks again under the lock: a person may have been quicker
    def unless_kept_from(by)
      lock!
      return false if kept_away? && by.start_with?("source:")

      yield
      true
    end
end
