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
        lost = Steps.missing(nodes, steps).flat_map { |step, ids| not_queued(step, ids) }
        [ *in_slices(lost) { search_for(it) }, *in_slices(unanswered(nodes)) { Steps.once_more(Tries.another(it)) } ].sum
      end

      def in_slices(pairs, &) = pairs.each_slice(SLICE).map(&)

      # From now on they wait in the queue: a memory may belong to a document of a later slice as well
      #
      # @return [Array<Array(Integer, Symbol)>]
      def not_queued(step, ids)
        waiting = @queued[step] ||= Set.new
        ids.select { waiting.add?(it) }.map { [ it, step ] }
      end

      # Asks for steps that were lost, but not for ever: one may be what kills its worker
      #
      # @param pairs [Array<Array(Integer, Symbol)>] memory and step
      # @return [Integer] how many jobs
      def search_for(pairs)
        again = Tries.another(pairs, :lost)
        (pairs - again).group_by(&:last).each { |step, given_up| HTM::StepFailures.record(given_up.map(&:first), step, Lost.new(Tries::MOST), attempts: Tries::MOST) }
        Steps.request(again)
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
