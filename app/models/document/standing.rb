# Whether a document is there, or was forgotten and by whom
module Document::Standing
  def forgotten? = !forgotten_at.nil?

  # @return [Boolean] whether a person forgot it
  def kept_away? = forgotten? && !forgotten_by.start_with?("source:")

  # The word of a person stays theirs: a source changes nothing then
  #
  # @param by [String] an email, or "source:<id>"
  # @return [Boolean] whether that is so
  def give_up(by)
    lock!
    return false if kept_away? && by.start_with?("source:")

    update(forgotten_at: Time.current, forgotten_by: by)
    true
  end

  def take_back = update(forgotten_at: nil, forgotten_by: nil)
end
