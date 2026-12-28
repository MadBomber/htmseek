# What a source had, once it was asked for all that the plan wanted: which documents
# are there, which are lost, and which wait for another reading. Nothing is written.
class Reading::Found
  # What a reading knows before it asks
  #
  # known    - Array of Htmseek::Reading::Known
  # refusals - Reading::Refusals of the source
  # wary     - whether nothing is lost without a person's word
  # now      - Time
  Before = Data.define(:known, :refusals, :wary, :now) do
    # @return [Array<String>] keys of documents that were gone already
    def gone = known.select(&:gone).map(&:key)
  end

  # @param source [Source]
  # @param listing [Htmseek::Listing]
  # @param reader [Htmseek::Source]
  # @param before [Before]
  # @return [Reading::Found]
  # @raise [Htmseek::Unavailable]
  def self.ask(source, listing, reader:, before:)
    odd      = Reading::OddEntries.new(listing)
    plan     = Htmseek::Reading::Plan.for(listing: odd.listing, known: before.known, refused: before.refusals.all, now: before.now)
    arrivals = Reading::Arrivals.new(plan, source.limit).fetch(reader, source.budget)
    new(plan, arrivals, odd, before)
  end

  attr_reader :plan, :arrivals

  # @param plan [Htmseek::Reading::Plan]
  # @param arrivals [Reading::Arrivals] that are fetched
  # @param odd [Reading::OddEntries]
  # @param before [Before]
  def initialize(plan, arrivals, odd, before)
    @arrivals = arrivals
    @odd      = odd
    @before   = before
    @away     = arrivals.away(keys(plan.changed))
    @there    = keys(plan.seen) + arrivals.here
    @plan     = plan.with(**losses(plan).to_h)
  end

  # @return [Boolean] whether the source listed all it has
  def complete = @odd.listing.complete

  # What was gone before is there again only when it was seen or has arrived, and what said in an earlier
  # reading that it is gone is not there for being listed
  #
  # @return [Array<String>] keys of all that is there
  def listed = all - @away - (@before.gone - @there) - said_before

  # @return [Array<String>] keys of the documents that a source had forgotten, and that are there
  def returned = keys(@plan.returned) & @there

  # @return [Array<String>] keys of those that were asked for
  def asked = keys(@plan.to_fetch) - keys(@arrivals.unasked)

  # @return [Hash{Htmseek::Entry => Array(String, String)}] what brought no document => what it is, and why
  def troubles = { **@arrivals.troubles, **@plan.doubtful.to_h { [ it, [ "doubt", Reading.short(it.doubt) ] ] }, **said_gone }

  # @return [Reading::Refusals::Keeps]
  def keeps
    Reading::Refusals::Keeps.new(listed: keys(@odd.listing.entries), waiting: keys(@plan.refused, @plan.absent, @arrivals.unasked), all_there: complete && !@plan.held)
  end

  # @return [Hash] numbers, as the columns of the reading's row
  def counts = { found: (all - @away).size, left_over: @arrivals.unasked.size, skipped:, failed: problems.size }

  # @return [Array<String>] what was wrong with documents, each with its key
  def problems = @arrivals.failures + @odd.problems.values

  private
    def keys(*lists) = lists.flatten.map(&:key)

    # @return [Array<String>] keys of all that the source lists as there
    def all = keys(@plan.to_fetch, @plan.seen, @plan.refused, @plan.doubtful)

    # @return [Array<String>] keys that were gone in an earlier reading, and of which this one knows nothing new
    def said_before = @said_before ||= @before.refusals.lost - @there - keys(@arrivals.troubles.keys)

    # @return [Htmseek::Reading::Losses]
    def losses(plan)
      changed = keys(plan.changed)
      cut     = keys(@arrivals.unasked).intersect?(changed)
      answers = Htmseek::Reading::Losses::Answers.new(asked: changed - keys(@arrivals.unasked), away: @away, before: said_before, cut:)
      losses  = Htmseek::Reading::Losses.of(@odd.listing, @before.known, answers)
      @before.wary ? losses.doubted : losses
    end

    # @return [Integer] those that are there, and of which nothing was taken
    def skipped
      now = @arrivals.keys("skip", "withdrawn") - @away
      now.size + @plan.refused.size + @plan.doubtful.size - @odd.problems.size
    end

    # A person who is asked about losses is asked about these too, so they are remembered until then
    def said_gone = @plan.held ? @odd.listing.entries.select(&:gone).index_with { [ "gone", "The source says that it is gone" ] } : {}
end
