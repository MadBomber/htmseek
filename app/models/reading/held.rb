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
  def confirm(by:) = accept_losses(by) ? lose_missing : 0

  # The same for a page, where nobody waits until thousands are forgotten: a job does that
  #
  # @param by [String]
  # @return [Integer] how many will be taken for gone; 0 when somebody was quicker
  def confirm_later(by:)
    count = missing.count
    return 0 unless accept_losses(by)

    ForgetLossesJob.perform_later(source.collection_id, id)
    count
  end

  # Takes for gone what is still missing, once somebody has said so. It can be done again: what came back
  # meanwhile is not missing any more, and what is lost already is left alone.
  #
  # @return [Integer] how many this time
  def lose_missing
    return 0 unless decision == "gone" && source

    Reading::Losses.new(source).call(missing.select_map(:document_id)) { |count| this.update(gone: Sequel[:gone] + count) }.tap { refresh }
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
    # @return [Boolean] false when somebody was quicker
    def accept_losses(by)
      db.transaction { decide("gone", by).tap { |decided| source.settle_losses(self) if decided } }
    end

    # Once only
    def decide(decision, by)
      decided = this.where(held: true, decision: nil).update(decision:, decided_by: by) == 1
      refresh
      decided
    end
end
