# frozen_string_literal: true

require_relative "backlog"

module Htmseek
  module Memory
    # Propositions belong to a robot, the first that remembered the text they are taken from
    class NoRobot < HTM::Error
      def initialize = super("No robot remembers this text, so there is none its propositions could belong to")
    end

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
      # the robots note down is little, and somebody waits for it. A slow step is one number later for each
      # PER slow steps that its collection has waiting when it is asked for, so that a small collection is not
      # behind all the pieces of a big one. A job that waits keeps its number.
      FIRST = 0
      QUICK = 10
      SLOW  = 20
      LAST  = 40
      PER   = 100

      SLOW_STEPS = %i[tags propositions entities].freeze

      QUICK_JOBS = %w[GenerateEmbeddingJob GenerateEmbeddingsBatchJob GenerateRelationshipsJob].map { "HTM::Jobs::#{it}" }.freeze

      # For HTM's jobs in the queue
      module Queued
        def self.included(job)
          job.queue_with_priority { Steps.priority(arguments.first, HTM::Namespace.home) }
          job.before_enqueue { await_end if step }
          job.around_perform { |one, work| one.noting { work.call } }
        end

        # Its document is waited for again, whoever asks: a person, the sweep, a caretaker that gave a memory
        # another text, or HTM itself, as for the relations after a step that may have been the last one.
        #
        # A job that is tried again goes into the queue whatever happens here: PostgreSQL may be what it failed
        # for, and its document is waited for since the first time.
        def await_end
          Relations.asked(memories.first) if relations?
          Landing.of(memories)&.await(memories)
        rescue StandardError => e
          raise unless executions.positive?

          HTM.logger.warn "HTMseek: before #{step} of #{memories} is tried again: #{e.class}: #{e.message}"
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
      def once_more(pairs, &)
        rebuild = pairs.select { |node_id, step| HTM::StepFailures.list(node_id:, step:).any?(&:rebuild) }
        pairs.each { |node_id, step| HTM::StepFailures.clear(node_id, step) }
        request(pairs, rebuild:, &)
      end

      # Every step is asked for here. Its document is waited for again before, as the job may be quick.
      #
      # @param pairs [Array<Array(Integer, Symbol)>] memory and step
      # @param rebuild [Array<Array(Integer, Symbol)>] those of them that are done, but anew
      # @yieldparam pair [Array(Integer, Symbol)] each that is in the queue now
      # @return [Integer] how many jobs
      def request(pairs, rebuild: [])
        ids = pairs.map(&:first)
        Landing.of(ids)&.await(ids)
        queued = pairs.select do |pair|
          HTM::StepFailures.enqueue(*pair, rebuild: rebuild.include?(pair)).tap { yield pair if it && block_given? }
        end
        without_robot((pairs - queued).filter_map { |node_id, step| node_id if step == :propositions })
        queued.size
      end

      # HTM puts no job into the queue for propositions that would belong to nobody, and does not say so
      #
      # @param node_ids [Array<Integer>] of which some may be forgotten by now
      # @return [void]
      def without_robot(node_ids)
        there = node_ids.any? ? HTM::Models::Node.with_ids(node_ids).select_map(HTM::Models::Node::ID) : []
        return if there.empty?

        HTM::StepFailures.record(there, :propositions, NoRobot.new)
        look_after(there)
      end

      # @param job [String] name of one of HTM's
      # @param namespace [String] it works in
      # @return [Integer]
      def priority(job, namespace)
        collection = ::Collection.first(namespace:) or return FIRST
        return QUICK if QUICK_JOBS.include?(job)

        [ SLOW + (Backlog.new(collection).slow_steps(upto: (LAST - SLOW) * PER) / PER), LAST ].min
      end
    end
  end
end
