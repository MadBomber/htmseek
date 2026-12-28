# A reading that missed so many documents that it took none of them for gone. A
# person says what is right; if nobody does, the next reading looks again.
module Reading::Held
  def held? = held

  # @return [Boolean] whether somebody still has to say what is right
  def undecided? = held? && decision.nil?

  # @return [Sequel::Dataset] the listings of what the source had before, and not in this
  #   reading. Where the source did not list all it has, only of what said that it is gone
  def missing
    began  = created_at
    unseen = source.listings_dataset.where(gone_at: nil).where { last_seen_at < began }
    complete ? unseen : unseen.where(document_id: source.candidates.where(key: source.refusals_dataset.lost.select(:key)).select(:id))
  end

  # They are gone: what becomes of them is the source's setting
  #
  # @param by [String] email of who says so
  # @return [Integer] how many
  def confirm(by:)
    db.transaction do
      next 0 unless decide("gone", by)

      source.settle_losses(self)
      Reading::Losses.new(source).call(missing.select_map(:document_id)).tap { |count| update(gone: gone + count) }
    end
  end

  # They are not gone: the source did not show all it has
  #
  # @param by [String]
  # @return [Boolean] false when somebody was quicker
  def dismiss(by:) = decide("kept", by)

  # @return [String] what became of it
  def verdict
    return "Some were missing, and none was taken for gone until somebody says so" unless decision

    "#{decided_by} said that the missing ones are #{"not " if decision == "kept"}gone"
  end

  private
    # Once only
    def decide(decision, by)
      decided = this.where(held: true, decision: nil).update(decision:, decided_by: by) == 1
      refresh
      decided
    end
end
