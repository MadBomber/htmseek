# Documents that a reading has to look at, new ones or changed ones. What is wrong
# with one of them is a matter of that one: it is left as it was, and what was wrong
# is remembered (Reading::Refusals).
class Reading::Arrivals
  # @return [Hash{Htmseek::Entry => Array(String, String)}] those that brought no document => what came
  #   instead, one of "skip", "withdrawn", "failed" and "gone", and why in words
  attr_reader :troubles

  # @return [Array<Htmseek::Entry>] for which there was no time or room left
  attr_reader :unasked

  # @param entries [Array<Htmseek::Entry>]
  def initialize(entries)
    @entries  = entries
    @given    = {}
    @troubles = {}
    @unasked  = []
  end

  # Asks for the documents that the listing did not bring. That may take a while.
  #
  # @param reader [Htmseek::Source]
  # @param budget [Reading::Budget]
  # @return [self]
  # @raise [Htmseek::Unavailable] then nothing can be read now
  def fetch(reader, budget)
    @entries.each do |entry|
      given = entry.document
      next @unasked << entry if !given && budget.spent?

      attempt(entry) { @given[entry] = given || budget.spend(reader.fetch(entry)) }
    end
    self
  end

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
