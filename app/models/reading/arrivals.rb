# Documents that a reading has to look at, new ones or changed ones. What is wrong
# with one of them is a matter of that one: it is left as it was, and what was wrong
# is remembered (Reading::Refusals).
class Reading::Arrivals
  # @return [Hash{Htmseek::Entry => Array(String, String)}] those that brought no document => what came
  #   instead, one of "skip", "withdrawn", "failed" and "gone", and why in words
  attr_reader :troubles

  # @param plan [Htmseek::Reading::Plan]
  # @param limit [Integer, nil] how many new documents may arrive, and as many again of those that were refused; nil: all
  def initialize(plan, limit)
    @entries  = plan.to_fetch
    @places   = [ plan.new, plan.again ].map { Places.new(it, limit) }
    @given, @troubles = Array.new(2) { {}.compare_by_identity } # an entry may bring a long text
  end

  # Asks for the documents that the listing did not bring. That may take a while. What brings
  # no document takes no place, so that those behind it are asked for as long as there is time.
  #
  # @param reader [Htmseek::Source]
  # @param budget [Reading::Budget]
  # @return [self]
  # @raise [Htmseek::Unavailable] then nothing can be read now
  def fetch(reader, budget)
    @entries.each do |entry|
      given = entry.document
      next if @places.any? { it.full_for?(entry) } || (!given && budget.spent?)

      attempt(entry) { arrive(entry, given || budget.fetch { reader.fetch(entry) }) }
    end
    self
  end

  # @return [Array<Htmseek::Entry>] for which there was no time or room left
  def unasked = @entries.reject { @given.key?(it) || @troubles.key?(it) }

  # @return [Array<String>] keys of the documents that are here
  def here = @given.keys.map(&:key)

  # Stores those of some entries that could be fetched, each by itself
  #
  # @param entries [Array<Htmseek::Entry>]
  # @yieldparam entry [Htmseek::Entry]
  # @yieldparam given [Htmseek::Document]
  # @yieldreturn [Boolean] whether it counts
  # @return [Integer] how many do
  def store(entries)
    @given.slice(*entries).count { |entry, given| attempt(entry) { Reading.db.transaction(savepoint: true) { yield entry, given } } }
  end

  # @param whats [Array<String>]
  # @return [Array<String>] keys of those that any of this came of
  def keys(*whats) = @troubles.select { |_, (came, _)| whats.include?(came) }.keys.map(&:key)

  # @param known [Array<String>] keys of documents that the collection has
  # @return [Array<String>] keys of documents that were listed, but were gone when they were asked for, or had nothing any more
  def away(known) = keys("gone") + (keys("withdrawn") & known)

  # @return [Array<String>] what was wrong with those that could not be read, each with its key
  def failures = @troubles.filter_map { |entry, (what, reason)| "#{entry.key}: #{reason}" if what == "failed" }

  private
    def arrive(entry, given)
      @given[entry] = given
      @places.each { it.take(entry) }
    end

    # @return [Object, nil] of the block; nil when it could not be done
    def attempt(entry)
      yield
    rescue Htmseek::Unavailable
      raise
    rescue Htmseek::Gone => e
      trouble(entry, "gone", e)
    rescue Htmseek::Skip => e
      trouble(entry, e.keep? ? "skip" : "withdrawn", e)
    rescue StandardError => e
      trouble(entry, "failed", e)
    end

    # @return [nil]
    def trouble(entry, what, error)
      @troubles[entry] = [ what, Reading.short(ErrorReport.new(error).first_line || error.class) ]
      nil
    end
end
