# frozen_string_literal: true

module Htmseek
  module Caretakers
    # A team's cases as the page shows them: the things side by side (Sides),
    # with what a person needs to decide. A case one of whose things is gone
    # meanwhile has fewer sides than it should and is left out.
    class Cases
      # @param dataset [Dataset] to say which article a proposition is from
      def initialize(dataset) = @dataset = dataset

      # @param slug [String]
      # @param pairs [Array<Array(String, Hash)>] key and case
      # @return [Array<Hash>] key:, why:, alike: (0 to 1, or nil), sides:, sure: (HTM would act without a robot)
      def show(slug, pairs)
        kinds = kinds(slug, pairs)
        kinds.zip(sides(slug, kinds.values)).filter_map { |(key, kind), found| kind.shown(key, found) }
      end

      private

      # @return [Hash{String => Kinds::Kind}]
      def kinds(slug, pairs) = pairs.to_h { |key, kase| [ key, Kinds.of(slug, kase) ] }

      def sides(slug, kinds) = Sides::TEAMS.fetch(slug).new(@dataset).of(kinds)
    end
  end
end
