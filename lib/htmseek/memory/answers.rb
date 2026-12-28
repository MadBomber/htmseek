# frozen_string_literal: true

module Htmseek
  module Memory
    # The answers of the crew that somebody kept (Crew::Kept). They are memories in a namespace of
    # their own and belong to no document. All they need is an embedding, so that a later question finds them.
    class Answers
      STEPS = %i[embedding].freeze
      FRESH = 3600 # seconds in which nobody asks where its embedding is

      # Within the namespace of the answers
      #
      # @return [Sequel::Dataset] those that should have their embedding by now
      def self.old(now = Time.now) = HTM::Models::Node.where { created_at < now - FRESH }

      # @param collection [::Collection]
      def initialize(collection) = @collection = collection

      # @return [Hash{Symbol => Integer}] waiting: and failed:
      def counts
        @collection.answers do
          { waiting: Steps.missing(HTM::Models::Node.dataset, STEPS).values.sum(&:size), failed: failed.size }
        end
      end

      # Asks once more for what failed. Not within a transaction.
      #
      # @return [Integer] how many jobs
      def again = @collection.answers { Steps.again(failed) }

      private

      # @return [Array<Integer>]
      def failed = STEPS.flat_map { HTM::StepFailures.node_ids(it) }
    end
  end
end
