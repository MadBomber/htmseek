# What a source had, once it was asked for all that the plan wanted: which documents
# are there, which are lost, and which wait for another reading. It writes nothing itself.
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
  # @yieldparam plan [Htmseek::Reading::Plan]
  # @yieldparam arrivals [Reading::Arrivals]
  # @yieldparam entries [Array<Htmseek::Entry>] a part that was asked for, see Reading::Arrivals#fetch
  # @return [Reading::Found]
  # @raise [Htmseek::Unavailable]
  def self.ask(source, listing, reader:, before:)
    odd      = Reading::OddEntries.new(listing)
    relook   = source.settings["relook_limit"]
    plan     = Htmseek::Reading::Plan.for(listing: odd.listing, known: before.known, refused: before.refusals.all, now: before.now, relook:)
    arrivals = Reading::Arrivals.new(plan, source.limit)
    arrivals.fetch(reader, source.budget) { |entries| yield plan, arrivals, entries if block_given? }
    new(plan, arrivals, odd, before)
  end

  attr_reader :plan, :arrivals

  # @param plan [Htmseek::Reading::Plan]
  # @param arrivals [Reading::Arrivals] that are fetched
  # @param odd [Reading::OddEntries]
  # @param before [Before]
  def initialize(plan, arrivals, odd, before)
    listing   = odd.listing
    @arrivals = arrivals
    @odd      = odd
    @learned  = Reading::Learned.new(plan, arrivals, before)
    losses    = Htmseek::Reading::Losses.of(listing, before.known, @learned.answers)
    @plan     = plan.with(**(before.wary ? losses.doubted : losses).to_h)
  end

  # @return [Boolean] whether the source listed all it has
  def complete = @odd.listing.complete

  # @return [Array<String>] keys of all that is there
  def listed = @learned.confirmed(all)

  # @return [Array<String>] keys of the documents that a source had forgotten, and that are there
  def returned = keys(@plan.returned) & @learned.there

  # @return [Array<String>] keys of those that were asked for
  def asked = keys(@plan.to_fetch) - keys(@arrivals.unasked)

  # @return [Hash{Htmseek::Entry => Array(String, String)}] what brought no document => what it is, and why
  def troubles = { **@arrivals.troubles, **@plan.doubtful.to_h { [ it, [ "doubt", Reading.short(it.doubt) ] ] }, **said_gone }

  # @return [Reading::Refusals::Keeps]
  def keeps
    Reading::Refusals::Keeps.new(listed: keys(@odd.listing.entries), waiting: keys(@plan.refused, @plan.absent, @plan.later, @arrivals.unasked), all_there: complete && !@plan.held)
  end

  # @return [Hash] numbers, as the columns of the reading's row
  def counts = { found: (all - @learned.away).size, left_over: @arrivals.unasked.size, skipped:, failed: problems.size }

  # @return [Array<String>] what was wrong with documents, each with its key
  def problems = @arrivals.failures + @odd.problems.values

  private
    def keys(*lists) = lists.flatten.map(&:key)

    # @return [Array<String>] keys of all that the source lists as there
    def all = keys(@plan.to_fetch, @plan.seen, @plan.later, @plan.refused, @plan.doubtful)

    # @return [Integer] those that are there, and of which nothing was taken
    def skipped
      now = @arrivals.keys("skip", "withdrawn") - @learned.away
      now.size + @plan.refused.size + @plan.doubtful.size - @odd.problems.size
    end

    # A person who is asked about losses is asked about these too, so they are remembered until then
    def said_gone = @plan.held ? @odd.listing.entries.select(&:gone).index_with { [ "gone", "The source says that it is gone" ] } : {}
end
