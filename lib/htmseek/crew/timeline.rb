# frozen_string_literal: true

require_relative "text"
require_relative "vega"

module Htmseek
  module Crew
    # Some years of a timeline: how many articles are about its subject, and how many there are
    Span = Data.define(:years, :number, :of) do
      # @param rows [Array<Hash>] see Timeline#rows
      def self.over(rows)
        number, of = %i[articles of].map { |count| rows.sum { it[count] } }
        new(years: "#{rows.first[:year]} to #{rows.last[:year]}", number:, of:)
      end

      # @return [Integer] percent
      def self.share(count, all) = all.zero? ? 0 : (100.0 * count / all).round

      def share = self.class.share(number, of)

      # @param joint [String] the words between the number and the years
      def told(joint) = "#{share}% (#{number} of the #{of} #{joint} #{years})"
    end

    # The articles about one subject, counted by year. What can be said about
    # the years is said here, so that no model has to judge a trend.
    class Timeline
      # Fewer years than this have no trend
      FEW = 4

      attr_reader :name, :articles

      # @param name [String] the subject; "" for all articles
      # @param articles [Array<Dataset::Article>] about it
      # @param per_year [Hash{Integer => Integer}] year => articles about anything
      # @param total [Integer] articles about anything, those without a year too
      def initialize(name, articles, per_year, total)
        @name     = name
        @articles = articles
        @per_year = per_year
        @total    = total
      end

      def article_ids = articles.map(&:id)

      # Every year from the first to the last article, those without one too
      #
      # @return [Array<Hash>] year:, about:, articles:, of:, ids:
      def rows
        by_year     = articles.group_by(&:year)
        first, last = @per_year.keys.minmax
        (first..last).map do |year|
          ids = by_year.fetch(year, []).map(&:id)
          { year:, about: name, articles: ids.size, of: @per_year.fetch(year, 0), ids: }
        end
      end

      # @return [String] as the writer reads it
      def facts
        counted = rows
        [ size, trend(counted), extremes(counted), "All years: #{counted.map { "#{it[:year]}: #{it[:articles]}" }.join(', ')}." ].compact.join(" ")
      end

      # @return [String]
      def size
        count = articles.size
        "#{count} of #{@total} articles#{" (#{Span.share(count, @total)}%) are about #{name}" unless name.empty?}."
      end

      # The two halves of the time beside each other. Of a subject the share counts, since the memory has not the same number of articles for each year.
      #
      # @return [String, nil]
      def trend(rows)
        count = rows.size
        return if count < FEW

        early, late = rows.each_slice((count / 2.0).ceil).map { Span.over(it) }
        return [ early, late ].map { "#{it.years}: #{it.number} articles." }.join(" ") if name.empty?

        "Change: the share of articles about #{name} #{Timeline.course(late.share - early.share)}, from #{early.told('articles of')} to #{late.told('of')}."
      end

      # @param change [Integer] in percent
      def self.course(change)
        return "stayed about the same" if change.abs < 3

        change.positive? ? "rose" : "fell"
      end

      # @return [String, nil]
      def extremes(rows)
        return if rows.size < FEW

        by_count = rows.group_by { it[:articles] }.transform_values { |same| Text.list(same.map { it[:year] }) }
        (least, low), (most, high) = by_count.minmax_by(&:first)
        "Most in one year: #{most}, in #{high}. Fewest: #{least}, in #{low}." unless least == most
      end
    end

    # The timelines of one chart, beside each other
    class Comparison
      # Between two subjects
      JOINT = /\s+(?:vs\.?|versus|and)\s+|\s*[,;]\s*/i

      # @return [Array<String>] at most three; "" for all articles
      def self.subjects(about)
        named = about.split(JOINT).reject(&:empty?).uniq.first(3)
        named.empty? ? [ "" ] : named
      end

      # @param about [String] one subject or some
      # @param all [Array<Dataset::Article>]
      # @yieldparam subject [String]
      # @yieldreturn [Array<Dataset::Article>] the articles about it
      # @return [Comparison] of the subjects that have articles; of none when no article has a year
      def self.of(about, all)
        per_year = all.filter_map(&:year).tally
        subjects = per_year.empty? ? [] : subjects(about)
        new(subjects.map { Timeline.new(it, yield(it), per_year, all.size) }.reject { it.articles.empty? })
      end

      # @param lines [Array<Timeline>]
      def initialize(lines) = @lines = lines

      def empty?      = @lines.empty?
      def article_ids = @lines.flat_map(&:article_ids).uniq
      def names       = @lines.map(&:name)
      def rows        = @lines.flat_map(&:rows)
      def facts       = @lines.map(&:facts).join("\n")
      def title       = "Articles#{" about #{names.join(' and ')}" unless names == [ "" ]} by year"
      def spec        = @lines.one? ? Vega.year_bars(rows) : Vega.year_lines(rows, names)
    end
  end
end
