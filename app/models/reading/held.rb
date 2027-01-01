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
    return unseen if complete

    # A later reading may report other keys gone. An old decision does not cover those.
    ended = finished_at
    lost  = source.refusals_dataset.lost.where { updated_at <= ended }
    unseen.where(document_id: source.candidates.where(key: lost.select(:key)).select(:id))
  end

  # They are gone: what becomes of them is the source's setting
  #
  # @param by [String] email of who says so
  # @return [Integer] how many
  def confirm(by:) = accept_losses(by) ? lose_missing : 0

  # The same for a page, where nobody waits until thousands are forgotten: a job does that
  #
  # @param by [String]
  # @return [Integer, nil] how many will be taken for gone; nil when somebody was quicker
  def confirm_later(by:)
    count = missing.count
    return unless accept_losses(by)

    queue_losses
    count
  end

  # The decision is stored already. If the queue refuses, the tick tries again.
  def queue_losses
    ForgetLossesJob.perform_later(source.collection_id, id) or raise ActiveJob::EnqueueError, "the queue did not take the job"
  rescue ActiveJob::EnqueueError, SolidQueue::Job::EnqueueError => e
    Rails.logger.error("Could not queue the losses of reading #{id}: #{ErrorReport.new(e).summary}")
  end

  # Takes for gone what is still missing, once somebody has said so. It can be done again, and readings may
  # go on beside it: each part looks anew at what is missing, so what a reading found again meanwhile is left
  # alone, and it ends when the word no longer stands.
  #
  # @return [Integer] how many this time
  def lose_missing
    return 0 unless still_gone?

    still = missing
    Reading::Losses.new(source).call(still.select_map(:document_id), among: still, go_on: method(:still_gone?)) do |count|
      this.update(gone: Sequel[:gone] + count)
    end
  end

  # @return [Boolean] whether somebody said that what it missed is gone, and nobody has said since, of a later
  #   reading of its source, that it is not. False too when its source was removed
  def still_gone?
    later = Sequel[:id] > id
    !this.where(decision: "gone").empty? && self.class.where(source_id:, decision: "kept").where(later).empty?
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
