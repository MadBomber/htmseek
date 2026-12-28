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

        cells = spans.map { column(it, names) }.transpose
        { spans:, rows: names.zip(cells).map { |name, counted| { **name, cells: counted } } }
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

      # @param span [Array(Integer, Integer)]
      # @param names [Array<Hash>] see names
      # @return [Array<Integer>] documents of the span that have each name
      def column((first, last), names)
        set     = @set.narrowed { it.in_years(first..last) }
        counted = set.facets(by: { entities: { limit: ResultSet::KEPT } })[:entities]
        names.map { |name| counted.fetch(name[:text]) { absent(set, name, counted.size) } }
      end

      private

      def row(group, value)
        text, filter, on, total = value.to_h.values_at(:text, :filter, :on, :count)
        label, about = group.to_h.values_at(:label, :about)
        { text:, label:, place: @place.domain.kind(about[:type])&.place, filter:, on:, total: }
      end

      # A name that was not counted is in no document, unless the list was full, or it was chosen under another spelling
      def absent(set, name, listed)
        chosen, filter = name.values_at(:on, :filter)
        return 0 unless chosen || listed >= ResultSet::KEPT

        set.narrowed { it.with(Query::Filter.read(filter)) }.total
      end
    end
  end
end
