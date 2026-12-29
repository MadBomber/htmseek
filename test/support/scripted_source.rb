# A source that answers each key as a test says, with readings that may ask for a few documents only
module ScriptedSource
  # What a reading is asked for, and in which order
  class Reader
    attr_reader :asked

    # @param answers [Hash{String => Object}] key => a text, an error to raise, or what its entry has: { gone: true }
    # @param stamp [String, nil] of each entry
    def initialize(answers, stamp:, complete:)
      @answers, @stamp, @complete = answers, stamp, complete
      @asked = []
    end

    def list = Htmseek::Listing.new(complete: @complete, entries: @answers.map { |key, answer| Htmseek::Entry.new(key:, stamp: @stamp, **(answer.is_a?(Hash) ? answer : {})) })

    def fetch(entry)
      @asked << entry.key
      answer = @answers.fetch(entry.key)
      answer.is_a?(Exception) ? raise(answer) : Htmseek::Document.new(title: entry.key, text: answer)
    end
  end

  # A budget that is spent after so many documents that were asked for
  class Few < Reading::Budget
    def initialize(count)
      super(minutes: 60, megabytes: 100)
      @count = count
    end

    def spent? = (@count -= 1).negative?
  end

  GONE    = Htmseek::Gone.new("404")
  SKIP    = Htmseek::Skip.new("no text in it")
  EMPTIED = Htmseek::Skip.new("it is empty now", keep: false)

  # Reads @source as a job does, with a row of its own
  #
  # @param answers [Hash, Array] as for Reader, or keys that each have a text
  # @param few [Integer, nil] how many documents this reading has time for
  # @return [Reading]
  def scripted(answers, stamp: "1", complete: true, few: nil)
    answers = answers.index_with { "Text of #{it}." } if answers.is_a?(Array)
    source  = Source[@source.id]
    @reader = Reader.new(answers.transform_keys(&:to_s), stamp:, complete:)
    reading = source.add_reading({})
    reading.start
    reading.associations[:source] = source
    budget = few ? Few.new(few) : source.budget
    source.stub(:budget, budget) { reading.take(@reader.list, reader: @reader) }.refresh
  end

  # @return [Array<String>] keys that the last reading asked for
  def asked = @reader.asked

  def keys(range, name = "d") = range.map { format("#{name}%03d", it) }

  # @return [Array<String>] keys of the documents that the source has now
  def there = listed.where(gone_at: nil).select_order_map(:key)

  def forgotten = Source[@source.id].candidates.dropped.select_order_map(:key)

  # @return [Reading, nil] the one that asks
  def question = Source[@source.id].held_reading

  def change(**) = Source[@source.id].update(**)

  private
    def listed = Source[@source.id].listings_dataset.join(:htmseek_documents, id: :document_id)
end
