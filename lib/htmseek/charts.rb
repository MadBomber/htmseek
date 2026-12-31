# frozen_string_literal: true

module Htmseek
  # What the Distributions tab draws of a result set: the years, the facets and
  # the terms as bars, and what the documents name, and when. All of it is counted
  # by HTM; no document is read, so it is the same at any size.
  #
  # The counts are those of the column (Htmseek::ResultSet::Counts), so a bar and
  # the line beside the results say the same number.
  class Charts
    %w[bars spans grid].each { require_relative "charts/#{it}" }

    # @param set [ResultSet]
    # @param place [ResultSet::Place] the one the set was made with
    def initialize(set, place)
      @set   = set
      @place = place
    end

    # @return [Hash] the answer of api/charts
    def to_h = { **ResultSet::Answer.about(@set), exact: @set.exact?, of: @set.whole.total, **drawn }

    private

    # Of the whole collection it is asked most often and is the same for everybody, so it is kept
    def drawn
      return count unless @set.query.empty?

      ResultSet::Asking.new(@place).keep([ :charts, @place.digest ]) { count }
    end

    # @return [Array<String>] the charts of which a second value would widen the search
    def widening = @set.asked.open_columns.map { "facet.#{it.facet.key}" }

    def count
      counts = @set.counts
      years  = counts.years
      { years: { now: years.now.to_a, all: years.all.to_a, undated: years.undated },
        groups: Bars.new(counts, widening:).to_a, grid: Grid.new(@set, @place).to_h }
    end
  end
end
