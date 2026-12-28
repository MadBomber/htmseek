# frozen_string_literal: true

module Htmseek
  module Memory
    # What HTM does with a memory once it is stored, each step a job of its own. That a step is done
    # is a stamp that HTM leaves on the memory (for the relations see Relations), that it failed a
    # record of HTM::StepFailures. Everything is within a collection.
    #
    # Several jobs may work on one memory at once, whatever the number of threads: a stamp is one
    # statement that leaves the others alone, propositions are stored under HTM::NodeMerge's shared
    # lock and HTM::CreationLock, and merging and forgetting take HTM::NodeMerge's lock for
    # themselves. A step that is run twice finds its stamp and asks no model.
    module Steps
      ALL = %i[embedding tags propositions entities relationships].freeze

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
          job.before_enqueue { await_end if step }
          job.around_perform { |one, work| one.noting { work.call } }
        end

        # Its document is waited for again, whoever asks: a person, the sweep, a caretaker that gave a memory
        # another text, or HTM itself, as for the relations after a step that may have been the last one
        def await_end
          Relations.asked(memories.first) if relations?
          Landing.of(memories)&.await(memories)
        end

        # Writes down what HTM does not, and looks what follows, also when the job fails
        def noting(&)
          relations? ? Relations.doing(memories.first, &) : yield
          Tries.forget(memories, step)
        ensure
          Steps.look_after(memories)
        end

        def relations? = step == :relationships

        # @return [Symbol, nil] nil for a job that is none of them
        def step = about.first

        # @return [Array<Integer>]
        def memories = about.last

        def about = ::QueuedSteps.of(*arguments)

        # @return [Hash] for the row of its run, see ::Run
        def notes
          namespace = HTM.db[:nodes].where(id: memories.first).get(:namespace)
          { job: arguments.first.demodulize, step: step&.to_s, about: { nodes: memories }, collection_id: ::Collection.holding(namespace)&.id }
        end
      end

      module_function

      # After each of HTM's jobs, also one that failed
      #
      # @param node_ids [Array<Integer>] that it was run for
      # @return [void]
      def look_after(node_ids)
        Landing.after_job(node_ids)
        ::ImportQueue.look
      rescue StandardError => e
        HTM.logger.warn "HTMseek: after the step of #{node_ids}: #{e.class}: #{e.message}" # the sweep looks again
      end

      # @param nodes [Sequel::Dataset, Array<Integer>] of HTM::Models::Node, or their numbers
      # @param steps [Array<Symbol>]
      # @return [Hash{Symbol => Array<Integer>}] step => the memories on which it is neither done nor failed. None for
      #   a memory that is forgotten, or merged into another.
      def missing(nodes, steps = ALL)
        nodes = HTM::Models::Node.with_ids(nodes) if nodes.is_a?(Array)
        id    = HTM::Models::Node::ID
        steps.index_with { |step| nodes.where(::Pipeline::Memories.waits(step)).order(id).select_map(id) }
      end

      # Asks for the steps that are missing. Not within a transaction.
      #
      # @param node_ids [Array<Integer>]
      # @return [Integer] how many jobs
      def ask(node_ids) = request(missing(node_ids).flat_map { |step, ids| ids.map { [ it, step ] } })

      # Asks again for the steps that failed, for a person: also for those that the sweep has given up
      #
      # @param node_ids [Array<Integer>]
      # @param steps [Array<Symbol>]
      # @return [Integer] how many jobs
      def again(node_ids, steps = ALL)
        steps.sum do |step|
          failed = HTM::StepFailures.node_ids(step) & node_ids
          Tries.forget(failed, step)
          once_more(failed.map { [ it, step ] })
        end
      end

      # They wait from then on, and no longer count as failed
      #
      # @param pairs [Array<Array(Integer, Symbol)>] memory and step
      # @return [Integer] how many jobs
      def once_more(pairs)
        rebuild = pairs.select { |node_id, step| HTM::StepFailures.list(node_id:, step:).any?(&:rebuild) }
        pairs.each { |node_id, step| HTM::StepFailures.clear(node_id, step) }
        request(pairs, rebuild:)
      end

      # Every step is asked for here. Its document is waited for again before, as the job may be quick.
      #
      # @param pairs [Array<Array(Integer, Symbol)>] memory and step
      # @param rebuild [Array<Array(Integer, Symbol)>] those of them that are done, but anew
      # @return [Integer] how many jobs
      def request(pairs, rebuild: [])
        ids = pairs.map(&:first)
        Landing.of(ids)&.await(ids)
        pairs.count { |node_id, step| HTM::StepFailures.enqueue(node_id, step, rebuild: rebuild.include?([ node_id, step ])) }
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
