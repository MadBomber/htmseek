# frozen_string_literal: true

module Htmseek
  class ResultSet
    # How the documents of a set spread over the years, the facets, the terms and
    # the names. The number at a value is the total one gets by choosing it.
    #
    # Choosing one that is counted over the set narrows it. A second value of a facet
    # with a single value would widen it, so there the others are counted as if none was
    # chosen: see Columns. The years beside the chosen ones keep their counts too.
    class Counts
      # One value of a facet, a term or a name
      #
      # filter - what chooses it, as in the address; on - whether it is chosen; below - whether a term has others below it
      Value = Htmseek::Value.define(:text, :count, :filter, on: false, below: nil)

      # Values that belong together
      #
      # of    - what api/values knows it by
      # about - Hash: what the page draws above it, such as its label
      # more  - whether there are more values than these
      Group = Htmseek::Value.define(:of, :label, :values, about: {}, more: false)

      %w[listing columns terms names years].each { require_relative "counts/#{it}" }

      # @param set [ResultSet]
      # @param place [Place]
      # @return [Hash] what all of these need of HTM, asked for at once: by: of HTM#facets
      def self.first_question(set, place)
        questions = [ Years, Columns, Terms, Names ].map { it.new(set, place).question }
        { **questions.reduce(:merge), metadata: questions.filter_map { it[:metadata] }.reduce(:merge) }
      end

      # @param set [ResultSet]
      # @param place [Place]
      def initialize(set, place)
        @set   = set
        @place = place
      end

      # @return [Years]
      def years = @years ||= Years.new(@set, @place)

      # @return [Array<Group>]
      def facets = @facets ||= Columns.new(@set, @place).groups
      def terms  = @terms ||= @place.within { Terms.new(@set, @place).groups }
      def names  = @names ||= @place.within { Names.new(@set, @place).groups }

      # All values of one of them, for "more" and for the palette
      #
      # @param of [String] "facet.room", "term..beds:north" (what is below it), "term.beds." (its first level) or "name.plant"
      # @param like [String] only those with this text in them, in any case
      # @return [Group, nil] nil when there is no such thing here
      def all_of(of, like: "")
        kind, key, path = of.split(".", 3)
        lister = { "facet" => Columns, "term" => Terms, "name" => Names }[kind] or return
        @place.within { lister.new(@set, @place).all(key.to_s, path.to_s, Listing.new(@set.query, limit: Listing::MOST, like:)) }
      end
    end
  end
end
