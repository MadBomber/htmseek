# Documents that a reading has to look at, new ones or changed ones. What is wrong
# with one of them is a matter of that one: it is left as it was, so the next
# reading tries it again.
class Reading::Arrivals
  # @return [Array<String>] what was wrong, each with the key of the document
  attr_reader :problems

  # @return [Array<String>] keys of documents that were listed, but were gone when they were asked for
  attr_reader :gone

  # @param entries [Array<Htmseek::Entry>]
  def initialize(entries)
    @entries  = entries
    @given    = {}
    @gone     = []
    @problems = []
  end

  # Asks for the documents that the listing did not bring. That may take a while.
  #
  # @param reader [Htmseek::Source]
  # @return [self]
  # @raise [Htmseek::Unavailable] then nothing can be read now
  def fetch(reader)
    @entries.each { |entry| attempt(entry.key) { @given[entry] = entry.document || reader.fetch(entry) } }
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
    @given.slice(*entries).count { |entry, given| attempt(entry.key) { Reading.db.transaction(savepoint: true) { yield entry, given } } }
  end

  private
    # @return [Object, nil] of the block; nil when it could not be done
    def attempt(key)
      yield
    rescue Htmseek::Unavailable
      raise
    rescue Htmseek::Gone
      @gone << key
      nil
    rescue StandardError => e
      @problems << "#{key}: #{ErrorReport.new(e).first_line}"
      nil
    end
end
