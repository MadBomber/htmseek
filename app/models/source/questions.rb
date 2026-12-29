# What a person has to decide about a source: at most one thing at a time, and until somebody has
module Source::Questions
  # @return [Reading, nil] the one that asks, while something is missing
  def held_reading = (undecided.all.find { it.missing.any? } if installed?)

  # @return [Integer] how many the jobs of confirmed readings still have to take for gone
  def losses_left
    return 0 unless installed?

    listings = readings_dataset.confirmed_losses.all.select(&:still_gone?).map { it.missing.select(:id) }
    listings.reduce { |one, other| one.union(other) }&.count || 0
  end

  # After a reading: of those that ask only one goes on. That is the new one, unless an earlier one knows
  # more, as its listing was complete. None does when everything was found again.
  #
  # @param reading [Reading] that is finished
  # @return [void]
  def keep_one_question(reading)
    asking = undecided.all.select { it.missing.any? && !reading.settled? }
    undecided.exclude(id: asking.max_by { [ it.complete ? 1 : 0, it.id ] }&.id).update(held: false)
    reading.refresh
  end

  # @return [Reading, nil] the last one after which documents were taken for gone without a question, for some days
  def last_loss(since = 3.days.ago)
    readings_dataset.finished.where(decision: nil).where { gone > 0 }.where { finished_at > since }.first
  end

  private
    def undecided = readings_dataset.finished.where(held: true, decision: nil)
end
