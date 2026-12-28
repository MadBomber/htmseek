# frozen_string_literal: true

module Htmseek
  class Observatory
    # What the newer half of the articles names more or less often than the older
    # half. Halves, and not years, so that both have as many articles.
    module Change
      SMALLEST_HALF = 8
      UNLIKELY      = 0.05
      ROWS          = 8 # terms shown for each direction of change

      module_function

      # @param slice [Slice]
      # @return [Hash] halves: sizes and dates; headings: and entities: see .terms
      def of(slice)
        both = halves(slice.articles)
        return { halves: nil } if both.first.size < SMALLEST_HALF

        halves, headings_each, ids = both.map { |half| [ span(half), headings_each(half, slice), half.map(&:id) ] }.transpose
        { halves:, headings_each:, **changed(slice, ids) }
      end

      # @param ids [Array(Array<Integer>, Array<Integer>)] articles of the older and the newer half
      # @return [Hash] headings: and entities:, see .terms
      def changed(slice, ids)
        { headings: terms(slice.heading_terms, *ids, least: 5, rows: ROWS), entities: terms(slice.namings.map(&:term), *ids, least: 4, rows: ROWS) }
      end

      # @return [Hash] size:, from: and to: its first and its last date
      def span(half) = { size: half.size, from: half.first.date.iso8601, to: half.last.date.iso8601 }

      # @return [Float] headings of an article, on average
      def headings_each(half, slice) = half.sum { slice.headings_of(it).size }.fdiv(half.size).round(1)

      # @param articles [Array<#date, #id>]
      # @return [Array<Array>] the older and the newer half, by date
      def halves(articles)
        dated = articles.select(&:date).sort_by { [ it.date, it.id ] }
        older = dated.first(dated.size / 2)
        [ older, dated.drop(older.size) ]
      end

      # @param terms [Array<Hash>] id:, name:, articles: [ids]
      # @param least [Integer] articles a term must have to be compared
      # @param rows [Integer] terms to keep for each direction
      # @return [Hash] compared: how many terms; unlikely: how many changed more than
      #   chance does; rows: those that changed most, the risen ones first
      def terms(terms, older, newer, least:, rows:)
        all = terms.map { compared(it, [ older, newer ]) }.select { it.values_at(:early, :late).sum >= least }
        { compared: all.size, unlikely: all.count { it[:unlikely] }, rows: most_changed(all.reject { it[:change].zero? }, rows) }
      end

      # @param terms [Array<Hash>] that changed
      # @return [Array<Hash>] the risen terms, the one that rose most first, then the fallen, that one last
      def most_changed(terms, rows)
        risen, fallen = terms.sort_by { rank(it) }.partition { it[:change].positive? }
        risen.first(rows) + fallen.first(rows).reverse
      end

      # @param halves [Array(Array<Integer>, Array<Integer>)] ids of the older and the newer half
      # @return [Hash] the term and how many articles of each half have it
      def compared(term, halves)
        early, late = found = halves.map { (term[:articles] & it).size }
        chance = chance(*found.zip(halves.map(&:size)).flatten)
        { **term, early:, late:, change: late - early, chance: chance.round(4), unlikely: chance < UNLIKELY }
      end

      # By it the term that changed most comes first, then the least likely
      def rank(term)
        change, chance, name = term.values_at(:change, :chance, :name)
        [ -change.abs, chance, name ]
      end

      # Fisher's exact test, two-sided: how often chance alone would split the
      # articles with a term at least this unevenly over the two halves
      #
      # @return [Float]
      def chance(early, older, late, newer)
        with   = early + late
        ways   = ->(count) { Math.exp(log_choose(older, count) + log_choose(newer, with - count) - log_choose(older + newer, with)) }
        actual = ways.(early)
        ([ 0, with - newer ].max..[ with, older ].min).sum { |count| ways.(count).then { it <= actual * (1 + 1e-9) ? it : 0.0 } }.clamp(0.0, 1.0)
      end

      def log_choose(all, some) = [ all, some, all - some ].map { Math.lgamma(it + 1).first }.reduce(:-)

      # Spearman's: 1 when one always grows with the other, 0 when they have nothing to do with each other
      #
      # @return [Float, nil] nil when there is too little to tell
      def rank_correlation(ones, others)
        size = ones.size
        return if size < 3

        middle     = (size + 1) / 2.0
        one, other = [ ones, others ].map { |values| ranks(values).map { it - middle } }
        spread     = squares(one) * squares(other)
        one.zip(other).sum { it.reduce(:*) } / Math.sqrt(spread) unless spread.zero?
      end

      def squares(values) = values.sum { it**2 }

      # @return [Array<Float>] place of each value; equal ones share the mean of theirs
      def ranks(values)
        sorted = values.sort
        values.map { |value| (sorted.index(value) + 1 + sorted.rindex(value) + 1) / 2.0 }
      end
    end
  end
end
