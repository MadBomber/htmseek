# frozen_string_literal: true

module Htmseek
  module Caretakers
    # The teams at work on one collection: their cases, and what was proposed.
    # Kept as long as the server runs, whatever is stored meanwhile, so that what
    # was applied can be taken back.
    class Office
      attr_reader :queue, :proposals

      # @param namespace [String] of the collection
      # @param queue [Queue]
      # @param proposals [Proposals]
      def initialize(namespace, queue: Office.queue(namespace), proposals: Proposals.new(queue:, settings: Caretakers.settings))
        @namespace = namespace
        @queue     = queue
        @proposals = proposals
      end

      # @return [Queue]
      def self.queue(namespace)
        settings = Caretakers.settings
        Queue.new(HTM::Robots.team_classes.to_h { |slug, team| [ slug, InBatches.on(slug, team.new(settings:)) ] }, namespace:)
      end

      # One page of a team's cases. What is gone meanwhile leaves the list, so that the next page starts in the right place.
      #
      # @return [Array<Hash>] see Cases#show, and proposal: the id of an open one
      def cases(slug, offset, limit, dataset)
        loop do
          pairs = queue.page(slug, offset, limit)
          shown = Cases.new(dataset).show(slug, pairs)
          gone  = pairs.map(&:first) - shown.map { it[:key] }
          return with_proposals(shown) if gone.empty?

          queue.drop(slug) { |key, _kase| gone.include?(key) }
        end
      end

      private

      def with_proposals(cases)
        open = proposals.open_ids
        cases.map { { **it, proposal: open[it[:key]] } }
      end
    end
  end
end
