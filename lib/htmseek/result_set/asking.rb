# frozen_string_literal: true

module Htmseek
  class ResultSet
    # Asks HTM to count. What the page shows of a whole collection is asked for most often,
    # takes longest and is the same for everybody, so it is kept until the collection changes.
    class Asking
      ROBOT = "Atlas Results"
      # A robot serves one caller at a time, and a model must not hold up the words of somebody else
      SLOW  = "Atlas Meaning"

      # What was worked out about a collection at one revision
      class Kept
        def initialize
          @guard = Mutex.new
          @now   = nil
        end

        # @param revision [Integer]
        # @return [Once] a new one when the revision is another
        def at(revision)
          @guard.synchronize do
            @now = [ revision, Once.new ] unless @now&.first == revision
            @now.last
          end
        end
      end

      ANSWERS = PerCollection.new { Kept.new }

      # Forgets all that is kept; for tests, whose collections are taken back
      def self.reset! = ANSWERS.clear

      # @param place [Place]
      # @param memory [#call] see ResultSet
      def initialize(place, memory: nil)
        @place  = place
        @memory = memory
      end

      # @param matching [Matching]
      # @param by [Hash] as for HTM#facets, and so are the others
      # @return [Hash] as HTM#facets gives it
      def facets(matching, by:, **asked)
        return nothing(by) if matching.nothing?

        ask = -> { with_memory(matching) { |htm| count(htm, matching, by:, **asked) } }
        # Only the first question, the one with ids: a visitor could ask for any number of others
        matching.query.empty? && asked[:ids] ? keep([ by, asked ], &ask) : ask.call
      end

      # @param matching [Matching]
      # @param documents [Array<Integer>] of those that match
      # @return [Array<Integer>] the memory in each that matches best
      def best_pieces(matching, documents)
        words, options = within(matching, documents)
        options = options.except(:min_similarity)
        with_memory(matching) { |htm| htm.recall(words, raw: true, observe: false, limit: documents.size, **options) }.map { it["id"] }
      end

      # @param matching [Matching]
      # @param documents [Array<Integer>] no more than HTM lists ids
      # @return [Array<Integer>] those that match
      def among(matching, documents)
        documents &= matching.documents if matching.documents
        return [] if documents.empty? || matching.nothing?

        words, options = within(matching, documents)
        with_memory(matching) { |htm| htm.facets(words, ids: true, **options) }[:ids]
      end

      # @param name [Object] of what is worked out
      # @return [Object] the block's, kept until the collection changes
      def keep(name, &) = ANSWERS[@place.collection].at(@place.revision).keep(name, &)

      private

      # @return [Array(String, Hash)] what HTM is asked about these documents only
      def within(matching, documents)
        words, options = matching.to_a
        [ words, { **options, metadata: { **options[:metadata], Matching::DOCUMENT => documents } } ]
      end

      def with_memory(matching, &)
        return @memory.call(&) if @memory

        Memory.with(matching.model? ? SLOW : ROBOT, namespace: @place.collection.namespace, revision: @place.revision, &)
      end

      # @param htm [HTM]
      # @return [Hash] of HTM#facets. By meaning with the vector that is there, when the words were asked for before
      def count(htm, matching, **asked)
        words, options = matching.to_a
        return Memory::QuestionVectors.facets(htm, words, **asked, **options) if matching.model?

        htm.facets(words, **asked, **options)
      end

      # @return [Hash] what HTM would say when nothing matches
      def nothing(by)
        counts = by.to_h { |name, asked| [ name, name == :metadata ? [ asked ].flatten.flat_map { it.is_a?(Hash) ? it.keys : it }.to_h { [ it.to_s, {} ] } : {} ] }
        { total: 0, total_is: :exact, capped: [], ids: [], **counts }
      end
    end
  end
end
