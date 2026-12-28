# What a source had, once it was asked for all that the plan wanted: which documents
# are there, which are lost, and which wait for another reading. Nothing is written.
class Reading::Found
  # @param source [Source]
  # @param listing [Htmseek::Listing]
  # @param reader [Htmseek::Source]
  # @param known [Array<Htmseek::Reading::Known>]
  # @param about [Hash] refused: and now:, as for Htmseek::Reading::Plan
  # @return [Reading::Found]
  # @raise [Htmseek::Unavailable]
  def self.ask(source, listing, reader:, known:, **about)
    odd      = Reading::OddEntries.new(listing)
    listing  = odd.listing
    plan     = Htmseek::Reading::Plan.for(listing:, known:, limit: source.limit, **about)
    arrivals = Reading::Arrivals.new(plan.to_fetch).fetch(reader, source.budget)
    away     = arrivals.away(plan.changed.map(&:key))
    losses   = Htmseek::Reading::Plan.losses(listing, known, away)
    losses   = losses.doubted if source.looks_elsewhere?
    new(plan.with(**losses.to_h), arrivals, odd, away)
  end

  attr_reader :plan, :arrivals

  # @param plan [Htmseek::Reading::Plan] with what is lost now that all was asked for
  # @param arrivals [Reading::Arrivals] that are fetched
  # @param odd [Reading::OddEntries]
  # @param away [Array<String>] keys that were listed, and had nothing when they were asked for
  def initialize(plan, arrivals, odd, away)
    @plan     = plan
    @arrivals = arrivals
    @odd      = odd
    @away     = away
  end

  # @return [Boolean] whether the source listed all it has
  def complete = @odd.listing.complete

  # @return [Array<String>] keys of all that is there
  def listed = keys(@plan.new, @plan.changed, @plan.seen, @plan.refused, @plan.doubtful) - @away

  # @return [Array<String>] keys of the documents that a source had forgotten, and that are there
  def returned = keys(@plan.returned) - @away

  # @return [Array<String>] keys of those that were asked for
  def asked = keys(@plan.to_fetch) - keys(@arrivals.unasked)

  # @return [Hash{Htmseek::Entry => Array(String, String)}] what brought no document => what it is, and why
  def troubles = { **@arrivals.troubles, **@plan.doubtful.to_h { [ it, [ "doubt", Reading.short(it.doubt) ] ] }, **said_gone }

  # @return [Reading::Refusals::Keeps]
  def keeps
    Reading::Refusals::Keeps.new(listed: keys(@odd.listing.entries), waiting: keys(@plan.refused, @plan.absent, @arrivals.unasked), all_there: complete && !@plan.held)
  end

  # @return [Hash] numbers, as the columns of the reading's row
  def counts
    unasked   = @arrivals.unasked
    left_over = unasked.size + @plan.left_over.size
    { found: (listed - keys(unasked)).size + left_over, left_over:, skipped:, failed: problems.size }
  end

  # @return [Array<String>] what was wrong with documents, each with its key
  def problems = @arrivals.failures + @odd.problems.values

  private
    def keys(*lists) = lists.flatten.map(&:key)

    # @return [Integer] those that are there, and of which nothing was taken
    def skipped
      now = @arrivals.keys("skip", "withdrawn") - @away
      now.size + @plan.refused.size + @plan.doubtful.size - @odd.problems.size
    end

    # A person who is asked about losses is asked about these too, so they are remembered until then
    def said_gone = @plan.held ? @odd.listing.entries.select(&:gone).index_with { [ "gone", "The source says that it is gone" ] } : {}
end
