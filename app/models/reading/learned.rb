# What a reading has learned of the documents that the collection knows, besides what the source lists
class Reading::Learned
  # @return [Array<String>] keys of those that were seen as they were, or have arrived
  attr_reader :there

  # @return [Array<String>] keys of those that had nothing when they were asked for, or nothing any more
  attr_reader :away

  # @return [Htmseek::Reading::Losses::Answers]
  attr_reader :answers

  # @param plan [Htmseek::Reading::Plan]
  # @param arrivals [Reading::Arrivals] that are fetched
  # @param before [Reading::Found::Before]
  def initialize(plan, arrivals, before)
    changed, left = [ plan.changed, arrivals.unasked ].map { |entries| entries.map(&:key) }
    @there   = plan.seen.map(&:key) + arrivals.here
    @away    = arrivals.away(changed)
    @gone    = before.gone
    said     = before.refusals.lost - @there - arrivals.troubles.keys.map(&:key)
    @answers = Htmseek::Reading::Losses::Answers.new(asked: changed - left, away: @away, before: said, cut: left.intersect?(changed))
  end

  # What was gone before is there again only when it was seen or has arrived. And what said in an earlier
  # reading that it is gone, and was not asked for in this one, is not there for being listed.
  #
  # @param listed [Array<String>] keys
  # @return [Array<String>] those of them that are there
  def confirmed(listed) = listed - @away - (@gone - @there) - @answers.before
end
