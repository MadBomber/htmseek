# frozen_string_literal: true

module Htmseek
  class ResultSet
    # A result set as the page gets it: what api/results and what is beside it answer.
    # Every value has the text of its filter, so no page has to put one together.
    class Answer
      # @param set [ResultSet]
      # @param settings [Hash] of the core
      def initialize(set, settings = Settings.section("core"))
        @set      = set
        @settings = settings
      end

      # The hits come first: they may be the first to find that the model does not answer, and the set is then that of
      # the words alone
      #
      # @return [Hash]
      def to_h
        hits = hits(@set.hits)
        { **about, exact: @set.exact?, of: @set.whole.total, page: @set.query.page, pages: @set.pages, size: @set.size, listed: @set.ids.size, sort: @set.sort,
          unknown: @set.unknown.map(&:to_s), meaning:, hits:, counts:, suggestions: @set.suggestions.map(&:to_h),
          limits: { graph: @settings["graph_limit"], listed: KEPT } }
      end

      # What every answer about a set begins with
      #
      # @param set [ResultSet]
      # @return [Hash]
      def self.about(set) = { query: set.query.to_s, total: set.total }

      # @return [Hash] of what is close in meaning, see ResultSet#close
      def close
        hits = hits(@set.close)
        { query: @set.query.to_s, hits:, trouble: @set.trouble }
      end

      # @return [Hash] of what is called by the words, see ResultSet#called
      def called = { query: @set.query.to_s, called: @set.called.map(&:to_h) }

      # @return [Hash] taken_in: how many there are with that taken in; nil when nobody can say without asking a model
      def close_total
        taken = @set.taken_in
        said  = { total: taken.total, exact: taken.exact? } if taken
        { query: @set.query.to_s, taken_in: (said unless @set.trouble) }
      end

      # @param of [String] see Counts#all_of
      # @param like [String]
      # @return [Hash, nil] nil when there is no such thing
      def values(of, like: "")
        group = @set.counts.all_of(of, like:) or return
        { **about, of:, values: listed(group), more: group.more }
      end

      private

      def about = self.class.about(@set)

      # @param hits [Array<Hit>]
      # @return [Array<Hash>] piece: only where there are several
      def hits(hits) = hits.map { |hit| hit.to_h.merge(marks: hit.marks.map(&:to_h)).then { it[:piece] ? it : it.except(:piece) } }

      # @param group [Counts::Group]
      # @return [Array<Hash>] below: only for terms
      def listed(group) = group.values.map { |value| value.to_h.then { it[:below].nil? ? it.except(:below) : it } }

      def meaning
        words, asked = @set.query.then { [ it.words?, it.meaning ] }
        { asked:, offered: words && !asked && @settings["search_by_meaning"], trouble: @set.trouble }
      end

      def counts
        counts = @set.counts
        years  = counts.years
        { years: { now: years.now.to_a, all: years.all.to_a, undated: years.undated },
          facets: groups(counts.facets), terms: groups(counts.terms), names: groups(counts.names) }
      end

      # @param groups [Array<Counts::Group>]
      def groups(groups) = groups.map { { **it.about, label: it.label, of: it.of, more: it.more, values: listed(it) } }
    end
  end
end
