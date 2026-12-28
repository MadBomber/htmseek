# frozen_string_literal: true

module Htmseek
  module Memory
    # Finds what got lost of the steps of a collection's documents, as when a worker was killed, and asks
    # for it again. What still waits in the queue is left alone.
    class Sweep
      # @param collection [::Collection]
      # @param queued [Hash{Symbol => Set<Integer>}] see QueuedSteps. It has to be from before this looks at the
      #   memories: a job that ends in between is not taken for one that got lost then.
      def initialize(collection, queued)
        @collection = collection
        @queued     = queued
      end

      # Not within a transaction, as it asks for jobs
      #
      # @return [Integer] how many jobs it asked for
      def call
        asked = @collection.within { Steps.request(missing) + try_again }
        Landing.new(@collection).all
        asked
      end

      private

      # @return [Array<Array(Integer, Symbol)>]
      def missing = Steps.missing(memories).flat_map { |step, ids| (ids - @queued.fetch(step, []).to_a).map { [ it, step ] } }

      # The steps that were given up because a model did not answer for too long, a few
      # times each. One that cannot succeed is left alone.
      def try_again
        given_up = HTM::StepFailures.list.select { it.attempts > HTM::Jobs::Runner::RETRIES }.map { [ it.node_id, it.step ] }
        Steps.once_more(Tries.another(given_up.select { |id, _| memories.include?(id) }))
      end

      # @return [Set<Integer>]
      def memories = @memories ||= ::Pipeline::Memories.of(::Document.where(collection_id: @collection.id).live).select_map(:node_id).to_set
    end
  end
end
