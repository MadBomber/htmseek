# The steps that the documents of a collection go through, and how far each is:
# stored, then what HTM's models do, then what the enrichers of the plugins add.
# All of it is read from what the steps left behind (Pipeline::Levels), so it is
# right whoever did them, and after a crash.
#
# A document is done when its text and all that the models make of it are there. An
# enricher that has still to answer does not hold it up, as that may take weeks;
# one that failed does count.
class Pipeline
  STATES = %w[waiting done failed].freeze

  # One step for some documents: how many wait for it, are done with it and failed at it.
  # name: "store", one of Htmseek::Memory::Steps::ALL, or "enricher:<name>"
  Tally = Data.define(:name, :title, *STATES.map(&:to_sym)) do
    def total = waiting + done + failed
  end

  attr_reader :collection

  # @param collection [Collection]
  def initialize(collection) = @collection = collection

  # @return [Array<Tally>] of the whole collection, in the order of the steps
  def steps = @steps ||= tallies(counted(levels.every_document).first)

  # @return [Hash{Integer => Array<Tally>}] number of a source => the same of its documents
  def steps_by_source = @steps_by_source ||= rows_by_source.transform_values { tallies(it) }

  # @return [Hash{String => Integer}] one of STATES => how many documents are in it
  def counts = @counts ||= states_in(counted(levels.every_document).first)

  # @return [Hash{Integer => Hash}] number of a source => the same of its documents
  def counts_by_source = @counts_by_source ||= rows_by_source.transform_values { states_in(it) }

  # @param documents [Sequel::Dataset]
  # @return [Hash{Integer => String}] number of each document that is not forgotten => its state
  def states(documents) = read { levels.of(documents).select_map(%i[document_id level]) }.to_h { |id, level| [ id, Step.state(level) ] }

  # @param documents [Sequel::Dataset]
  # @return [Array<Integer>] numbers of those of which some step failed
  def failed(documents) = read { levels.of(documents).where(level: Step::FAILED).order(:document_id).select_map(:document_id) }

  # @param documents [Sequel::Dataset] that are in the memory
  # @return [Array<Integer>] numbers of those with which the models have nothing more to do
  def landed(documents) = read { levels.of(documents).exclude(Step::WAITING => Levels::OF_HTM).select_map(:document_id) }

  private
    def levels = @levels ||= Levels.new(collection)

    # A query keeps to the namespace that it is run in, not to that it was made in
    def read(&) = collection.within(&)

    def rows_by_source
      @rows_by_source ||= counted(levels.every_document.join(:htmseek_listings, document_id: :document_id).group(:source_id), :source_id).to_h { [ it[:source_id], it ] }
    end

    # @param documents [Sequel::Dataset] of Levels
    # @param more [Array<Symbol>] columns it is grouped by
    # @return [Array<Hash>] with a number for each column and level, such as tags_1
    def counted(documents, *more)
      numbers = [ *levels.columns, :level ].product(Step::NAMES.keys).map do |column, level|
        Sequel.function(:count).*.filter(column => level).as(:"#{column}_#{level}")
      end
      read { documents.select(*more, *numbers).all }
    end

    def tallies(row)
      levels.steps.map(&:to_h).map { |step| Tally.new(**step.slice(:name, :title), **states_in(row, step[:column]).transform_keys(&:to_sym)) }
    end

    def states_in(row, column = :level) = STATES.index_with { row.fetch(:"#{column}_#{Step::NAMES.key(it)}") }
end
