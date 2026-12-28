# frozen_string_literal: true

module Htmseek
  class Charts
    # "What they name, and when": the names that most documents of the set have,
    # and how many of these have each in every span of years. A cell is the total
    # one gets by narrowing to its name and its years.
    class Grid
      ROWS = 9

      # @param set [ResultSet]
      # @param place [ResultSet::Place]
      def initialize(set, place)
        @set   = set
        @place = place
      end

      # @return [Hash, nil] spans: and rows:; nil when nothing is named or nothing has a date
      def to_h
        names = self.names
        spans = names.empty? ? [] : Spans.of(years)
        return if spans.empty?

        { spans:, rows: names.map { { **it, cells: counted(it, spans) } } }
      end

      # @return [Array<Hash>] the names that most documents have, whatever their type
      def names
        listing = ResultSet::Counts::Listing.new(@set.query, limit: ROWS)
        groups  = @place.within { ResultSet::Counts::Names.new(@set, @place, listing).groups }
        rows    = groups.flat_map { |group| group.values.map { row(group, it) } }
        rows.uniq { it[:filter] }.sort_by { [ -it[:total], it[:text] ] }.first(ROWS)
      end

      # @return [Array<Integer>] the years in which the set has documents
      def years
        chosen = @set.query.years
        @set.counts.years.now.keys.select { chosen.nil? || chosen.cover?(it) }
      end

      # One question for a name, whatever the spans: its documents with a date, counted by their years
      #
      # @param name [Hash] see names
      # @param spans [Array<Array(Integer, Integer)>]
      # @return [Array<Integer>] documents of each span that have the name
      def counted(name, spans)
        filter = Query::Filter.read(name[:filter])
        by_year = @set.narrowed { it.with(filter).in_years(1..9_999) }.facets(by: { time: :year }, except: %i[time])[:time]
        spans.map { within(by_year, *it) }
      end

      private

      def within(by_year, first, last) = by_year.sum { |year, count| year.between?(first, last) ? count : 0 }

      def row(group, value)
        text, filter, on, total = value.to_h.values_at(:text, :filter, :on, :count)
        label, about = group.to_h.values_at(:label, :about)
        { text:, label:, place: @place.domain.kind(about[:type])&.place, filter:, on:, total: }
      end
    end
  end
end
