# The new documents of a reading, on their way into the collection. What is wrong
# with one of them is a matter of that one: it is left out, and as nobody knows
# it then, the next reading tries it again.
class Reading::Arrivals
  # @return [Array<String>] what was wrong, each with the key of the document
  attr_reader :problems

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
    @entries.each do |entry|
      key = entry.key
      attempt(key) { @given[key] = entry.document || reader.fetch(entry) }
    end
    self
  end

  # @param source [Source]
  # @return [Integer] how many the collection has now
  def store(source)
    @given.count { |key, document| attempt(key) { source.db.transaction(savepoint: true) { Document.receive(source, key, document) } } }
  end

  # @return [Integer] documents that were listed, but were gone when they were asked for
  def gone = @gone.size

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
