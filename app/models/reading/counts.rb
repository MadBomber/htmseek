# What a reading came to, in numbers
module Reading::Counts
  # @return [Integer] documents it listed that the collection had already
  def present = found - added - left_over - failed - skipped

  # @return [Boolean] whether there is something for the import to do
  def brought_work? = added.positive? || changed.positive?

  # @return [Hash{Symbol => Integer}] what is only worth a word when there is any
  def leftovers = values.slice(:changed, :gone, :left_over, :skipped, :failed).select { |_, count| count.to_i.positive? }
end
