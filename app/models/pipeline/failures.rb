# What failed for good: a step of a memory, an enricher's question about a document, or storing one. Why, and
# trying it again. #where narrows it down to some of that.
class Pipeline::Failures
  # step: its title, message: what went wrong, in one line, error: the class of that
  Failure = Data.define(:document, :step, :name, :error, :message, :at)

  # What failed alike. steps: titles, message: of the last one
  Kind = Data.define(:error, :count, :steps, :message)

  # @param collection [Collection]
  # @param documents [Sequel::Dataset] of it that are looked at
  # @param only [Hash] of what failed with them, see Pipeline::Records
  def initialize(collection, documents, only = {})
    @collection = collection
    @documents  = documents
    @records    = Pipeline::Records.new(collection, documents, only)
    @only       = only
  end

  # @param step [String, nil] as in Pipeline::Tally
  # @param error [String, nil] a class
  # @param document [Integer, String, nil] number
  # @return [Pipeline::Failures] of what is looked at here those that are given
  def where(step: nil, error: nil, document: nil)
    self.class.new(@collection, document ? @documents.where(id: document.to_i) : @documents, { **@only, **{ name: step, error: }.compact })
  end

  # @return [Integer] how many documents
  def count = ids.size

  # @return [Integer] how many failures: a memory that two documents share counts once
  def size = by_error.sum(&:count)

  # @param limit [Integer] of documents
  # @return [Array<Failure>] each step that failed, the oldest document first
  def first(limit)
    chosen = Document.where(id: ids.first(limit))
    order  = Pipeline::Levels::TITLES.keys.map(&:to_s)
    known(Pipeline::Records.new(@collection, chosen, @only).all).uniq { it.to_h.values_at(:document, :name, :message) }
                                                                .sort_by.with_index { |one, at| [ one.document.id, order.index(one.name) || order.size, at ] }
  end

  # @param limit [Integer]
  # @return [Array<Failure>] each by itself, the last one first
  def latest(limit) = known(@records.latest(limit))

  # @return [Array<Kind>] what happened most, first
  def by_error
    @by_error ||= @records.by_error.map { |row| Kind.new(**row.slice(:error, :count, :message), steps: titles_of(row[:steps])) }
  end

  # Has it done again. Not within a transaction, as it asks for jobs.
  #
  # @return [Integer] how many documents
  def retry
    count.tap { Pipeline::Again.new(@collection, @records.all).call }
  end

  private
    def ids = @ids ||= @records.document_ids

    # @param rows [Array<Hash>]
    # @return [Array<Failure>]
    def known(rows)
      documents = documents_of(rows)
      rows.map do |row|
        row => { document_id:, name:, error:, message:, at: }
        Failure.new(document: documents[document_id], step: titles[name], name:, error:, message:, at:)
      end
    end

    def documents_of(rows) = Document.where(id: rows.pluck(:document_id).uniq).as_hash(:id)

    # @param names [Array<String>]
    # @return [Array<String>]
    def titles_of(names) = titles.values_at(*names)

    def titles = @titles ||= Pipeline::Titles.new(@collection)
end
