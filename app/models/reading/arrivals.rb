# Documents that a reading has to look at, new ones or changed ones. What is wrong
# with one of them is a matter of that one: it is left as it was, and what was wrong
# is remembered (Reading::Refusals).
class Reading::Arrivals
  # @return [Hash{Htmseek::Entry => Array(String, String)}] those that brought no document => what came
  #   instead, one of "skip", "failed" and "gone", and why in words
  attr_reader :troubles

  # @param entries [Array<Htmseek::Entry>]
  def initialize(entries)
    @entries  = entries
    @given    = {}
    @troubles = {}
  end

  # Asks for the documents that the listing did not bring. That may take a while.
  #
  # @param reader [Htmseek::Source]
  # @return [self]
  # @raise [Htmseek::Unavailable] then nothing can be read now
  def fetch(reader)
    @entries.each { |entry| attempt(entry) { @given[entry] = entry.document || reader.fetch(entry) } }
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

  # @param what [String]
  # @return [Array<String>] keys of those that this came of
  def keys(what) = @troubles.select { |_, (came, _)| came == what }.keys.map(&:key)

  # @return [Array<String>] keys of documents that were listed, but were gone when they were asked for
  def gone = keys("gone")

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
      trouble(entry, "skip", e)
    rescue StandardError => e
      trouble(entry, "failed", e)
    end

    # @return [nil]
    def trouble(entry, what, error)
      @troubles[entry] = [ what, Reading.short(ErrorReport.new(error).first_line || error.class) ]
      nil
    end
end
