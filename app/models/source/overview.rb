# What the page of the sources says of each: the last reading, whether one goes on,
# one that a person has to decide about, and what becomes of documents. Each is
# asked once for all of them.
class Source::Overview
  # The saved settings, each section read once
  class Once
    def initialize(store) = @rows = Hash.new { |rows, section| rows[section] = store.rows(section) }

    # @return [Hash] as the store's
    def rows(section) = @rows[section]
  end

  # @param sources [Array<Source>]
  def initialize(sources)
    @sources = sources
    @ids     = sources.map(&:id)
    @saved   = Once.new(Htmseek::Settings.store)
  end

  # @param source [Source] one of them, whose plugin is installed
  # @param key [String] one of Source::POLICIES
  # @return [String] as Source#policy
  def policy(source, key) = Htmseek::Settings.section(source.kind, source:, store: @saved).fetch(key)

  # @param source [Source] one of them
  # @return [Reading, nil]
  def last_reading(source) = newest[source.id]

  # @return [Boolean]
  def going_on?(source) = busy.include?(source.id)

  # @return [Reading, nil] as Source#held_reading
  def held_reading(source) = questions[source.id]

  private
    def newest   = @newest ||= last_of(Reading.dataset)
    def busy     = @busy ||= Reading.going_on.where(source_id: @ids).select_map(:source_id).to_set

    # @return [Hash{Integer => Reading}] number of a source => what a person has to decide
    def questions
      @questions ||= begin
        asking = Reading.finished.where(source_id: @ids, held: true, decision: nil).select_map(:source_id)
        @sources.index_by(&:id).slice(*asking).transform_values(&:held_reading)
      end
    end

    # @return [Hash{Integer => Reading}] number of a source => the last of its readings among these
    def last_of(readings)
      readings.where(source_id: @ids).distinct(:source_id).order(:source_id, Sequel.desc(:id)).all.to_h { [ it.source_id, it ] }
    end
end
