# frozen_string_literal: true

module Htmseek
  module Memory
    # What HTM's models do with a memory once it is stored, each step a job of its own. That a step
    # is done is a stamp that HTM leaves on the memory, that it failed a record of HTM::StepFailures;
    # nothing about it is written down here. Everything is within a collection.
    #
    # Several jobs may work on one memory at once, whatever the number of threads: a stamp is one
    # statement that leaves the others alone, propositions are stored under HTM::NodeMerge's shared
    # lock and HTM::CreationLock, and merging and forgetting take HTM::NodeMerge's lock for
    # themselves. A step that is run twice finds its stamp and asks no model.
    module Steps
      ALL = %i[embedding tags propositions entities].freeze

      # How soon a job is taken; the lowest number first. The quick steps of all documents come
      # before the slow ones of the first, so that searching by meaning does not wait for them. What
      # the robots note down is little, and somebody waits for it.
      FIRST = 0
      QUICK = 10
      SLOW  = 20

      QUICK_JOBS = %w[GenerateEmbeddingJob GenerateEmbeddingsBatchJob GenerateRelationshipsJob].map { "HTM::Jobs::#{it}" }.freeze

      # For HTM's jobs in the queue
      module Queued
        def self.included(job)
          job.queue_with_priority { Steps.priority(arguments.first, HTM::Namespace.home) }
          job.around_perform do |one, work|
            work.call
          ensure
            Steps.look_after(one.arguments.last)
          end
        end
      end

      module_function

      # After each of HTM's jobs, also one that failed
      #
      # @param params [Hash] what the job was run with
      # @return [void]
      def look_after(params)
        Landing.after_job(params)
        ::ImportQueue.look
      rescue StandardError => e
        HTM.logger.warn "HTMseek: after the step of #{params}: #{e.class}: #{e.message}" # the sweep looks again
      end

      # @param node_ids [Array<Integer>]
      # @return [Hash{Symbol => Array<Integer>}] step => the memories on which it is neither done nor failed. None for
      #   a memory that is forgotten, or merged into another.
      def missing(node_ids)
        nodes = HTM::Models::Node.with_ids(node_ids)
        id    = HTM::Models::Node::ID
        ALL.index_with { |step| HTM::StepFailures.without(nodes, step).order(id).select_map(id) }
      end

      # Asks for the steps that are missing. Not within a transaction.
      #
      # @param node_ids [Array<Integer>]
      # @return [Integer] how many jobs
      def ask(node_ids) = missing(node_ids).sum { |step, ids| ids.count { HTM::StepFailures.enqueue(it, step) } }

      # Asks again for the steps that failed. They wait from then on, and no longer count as failed.
      #
      # @param node_ids [Array<Integer>]
      # @return [Integer] how many jobs
      def again(node_ids)
        HTM::StepFailures::STEPS.keys.sum do |step|
          (HTM::StepFailures.node_ids(step) & node_ids).count { once_more(it, step) }
        end
      end

      def once_more(node_id, step)
        rebuild = HTM::StepFailures.list(node_id:, step:).any?(&:rebuild)
        HTM::StepFailures.clear(node_id, step)
        HTM::StepFailures.enqueue(node_id, step, rebuild:)
      end

      # @param job [String] name of one of HTM's
      # @param namespace [String] it works in
      # @return [Integer]
      def priority(job, namespace)
        return FIRST if ::Collection.where(namespace:).empty?

        QUICK_JOBS.include?(job) ? QUICK : SLOW
      end
    end
  end
end
