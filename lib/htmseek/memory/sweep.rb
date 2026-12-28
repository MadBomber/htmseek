# frozen_string_literal: true

module Htmseek
  module Memory
    # A step that never came to its end, however often it was asked for
    class Lost < HTM::Error
      def initialize(tries) = super("The job was lost, and again after each of #{tries} more tries; it may be what killed its process")
    end

    # Finds what got lost of the steps of a collection's documents and kept answers, as when a worker was
    # killed, and asks for it again. What still waits in the queue is left alone.
    #
    # It goes through the documents in slices, so that no query and no list grows with the collection.
    class Sweep
      SLICE = 500 # documents, or steps, at once

      # @param collection [::Collection]
      # @param queued [Hash{Symbol => Set<Integer>}] see QueuedSteps. It has to be from before this looks at the
      #   memories: a job that ends in between is not taken for one that got lost then.
      def initialize(collection, queued)
        @collection = collection
        @queued     = queued.transform_values(&:to_set)
      end

      # Not within a transaction, as it asks for jobs
      #
      # @return [Integer] how many jobs it asked for
      def call = slices.sum { documents(it) } + @collection.answers { look(Answers.old, steps: Answers::STEPS) }

      # @return [Enumerator<Sequel::Dataset>] all documents that are not forgotten, by their numbers
      def slices
        all = ::Document.where(collection_id: @collection.id).live
        Enumerator.new do |found|
          last = 0
          while (upto = all.where { id > last }.order(:id).limit(SLICE).from_self.max(:id))
            found << all.where(id: (last + 1)..upto)
            last = upto
          end
        end
      end

      private

      # @param slice [Sequel::Dataset]
      # @return [Integer] how many jobs
      def documents(slice)
        parts = ::Pipeline::Memories.of(slice).select(:node_id)
        asked = @collection.within { look(HTM::Models::Node.with_ids(parts)) }
        Landing.new(@collection).all(slice)
        asked
      end

      # @param nodes [Sequel::Dataset]
      # @return [Integer] how many jobs
      def look(nodes, steps: Steps::ALL)
        lost  = not_queued(Steps.missing(nodes, steps).flat_map { |step, ids| ids.map { [ it, step ] } })
        again = not_queued(unanswered(nodes))
        [ *in_slices(lost) { search_for(it) }, *in_slices(again) { answer(it) } ].sum
      end

      def in_slices(pairs, &) = pairs.each_slice(SLICE).map(&)

      # From now on they wait in the queue: a memory may belong to a document of a later slice as well
      #
      # @param pairs [Array<Array(Integer, Symbol)>] memory and step
      # @return [Array<Array(Integer, Symbol)>]
      def not_queued(pairs) = pairs.select { |node_id, step| (@queued[step] ||= Set.new).add?(node_id) }

      # Asks for steps that were lost, but not for ever: one may be what kills its worker
      #
      # @param pairs [Array<Array(Integer, Symbol)>] memory and step
      # @return [Integer] how many jobs
      def search_for(pairs)
        counted(pairs, :lost) do |again, queued|
          give_up(pairs - again)
          Steps.request(again) { queued << it }
        end
      end

      # @param pairs [Array<Array(Integer, Symbol)>] memory and step
      def give_up(pairs)
        most = Tries::MOST
        pairs.group_by(&:last).each { |step, lost| HTM::StepFailures.record(lost.map(&:first), step, Lost.new(most), attempts: most) }
      end

      # @return [Integer] how many jobs
      def answer(pairs) = counted(pairs, :tries) { |again, queued| Steps.once_more(again) { queued << it } }

      # Counts a try before its job is in the queue, as the job may be quick, and takes that back where none got there
      #
      # @param pairs [Array<Array(Integer, Symbol)>] memory and step
      # @param reason [Symbol] of Tries::REASONS
      # @yieldparam again [Array<Array(Integer, Symbol)>] those that may be tried once more
      # @yieldparam queued [Array] for those of them that got into the queue
      def counted(pairs, reason)
        again, queued = Tries.another(pairs, reason), []
        yield again, queued
      ensure
        Tries.take_back(again.to_a - queued.to_a, reason)
      end

      # The steps that were given up because a model did not answer for too long, a few
      # times each. One that cannot succeed is left alone, and so is one that was lost.
      #
      # @return [Array<Array(Integer, Symbol)>]
      def unanswered(nodes)
        failures = HTM.db[:step_failures].where(node_id: nodes.select(HTM::Models::Node::ID)).where { attempts > HTM::Jobs::Runner::RETRIES }
        failures.order(:id).select_map(%i[node_id step]).map { |node_id, step| [ node_id, step.to_sym ] }
      end
    end
  end
end
