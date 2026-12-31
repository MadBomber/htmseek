# How many documents of a collection each step is done with, waits for and failed at: of all, and of
# each source. The levels are worked out once and counted in the same statement.
class Pipeline::Counts
  LEVELS = :levels
  SOURCE = :source_id

  # @param levels [Pipeline::Levels]
  def initialize(levels) = @levels = levels

  # Within the collection
  #
  # @return [Hash{Integer, nil => Hash}] number of a source, nil: all of the collection => a number for
  #   each column and level, such as tags_1
  def to_h
    levels = HTM.db.from(LEVELS)
    listed = levels.join(:htmseek_listings, document_id: :document_id).group(SOURCE).select(SOURCE, *numbers)
    levels.select(Sequel.cast(nil, :bigint).as(SOURCE), *numbers).union(listed, all: true, from_self: false)
          .with(LEVELS, @levels.every_document, materialized: true).as_hash(SOURCE)
  end

  private
    # @return [Array<Sequel::SQL::AliasedExpression>]
    def numbers
      @numbers ||= [ *@levels.columns, :level ].product(Pipeline::Step::NAMES.keys).map do |column, level|
        Sequel.function(:count).*.filter(column => level).as(:"#{column}_#{level}")
      end
    end
end
