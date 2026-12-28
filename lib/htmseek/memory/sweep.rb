# frozen_string_literal: true

module Htmseek
  module Memory
    # Finds what got lost of the steps of a collection's documents, as when a worker was killed, and asks
    # for it again. What still waits in the queue is left alone.
    class Sweep
      # A memory without relations may have none, so only those that changed lately are looked at again
      LATELY = 3 * 86_400 # seconds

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
        asked = @collection.within { [ *missing, *unrelated ].count { |id, step| HTM::StepFailures.enqueue(id, step) } + try_again }
        Landing.new(@collection).all
        asked
      end

      private

      # @return [Array<Array(Integer, Symbol)>]
      def missing = Steps.missing(memories).flat_map { |step, ids| lost(ids, step) }

      # HTM leaves no stamp for the relations. They come after the embedding, so a job may be lost in between.
      def unrelated
        step    = :relationships
        related = HTM::Models::NodeRelationship.select(:source_id).union(HTM::Models::NodeRelationship.select(:target_id), from_self: false)
        id      = HTM::Models::Node::ID
        nodes   = HTM::Models::Node.where(id => memories).exclude(embedding: nil).exclude(id => related).exclude(id => HTM::StepFailures.node_ids(step))
        lost(nodes.where { updated_at > Time.now - LATELY }.select_map(id), step)
      end

      # The steps that were given up because a model did not answer for too long. One that cannot succeed is left alone.
      def try_again
        given_up = HTM::StepFailures.list.select { it.attempts > HTM::Jobs::Runner::RETRIES }.map { [ it.node_id, it.step ] }
        given_up.count { |id, step| memories.include?(id) && Steps.once_more(id, step) }
      end

      # @return [Set<Integer>]
      def memories = @memories ||= ::Pipeline::Memories.of(::Document.where(collection_id: @collection.id).live).select_map(:node_id).to_set

      def lost(ids, step) = (ids - @queued.fetch(step, []).to_a).map { [ it, step ] }
    end
  end
end
