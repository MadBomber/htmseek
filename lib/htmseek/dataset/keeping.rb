# frozen_string_literal: true

module Htmseek
  class Dataset
    # The dataset of one collection that was read last. It is read again when
    # the collection's revision is another: a number that is raised by whoever
    # has stored something there, also in another process.
    class Shelf
      # @param namespace [String]
      # @param read [#call] gets the namespace, gives a Dataset; a test seam
      def initialize(namespace, read: Dataset.method(:read))
        @namespace = namespace
        @read      = read
        @guard     = Mutex.new
        @dataset = @seen = @reader = nil
      end

      # Read on first use. When the memory has changed since, the old one is
      # given until the new one has been read, so that nobody waits for it.
      #
      # @param revision [Integer] of the collection, now
      # @return [Dataset]
      def current(revision)
        @guard.synchronize do
          @dataset ||= read.tap { @seen = revision }
          @reader = Thread.new { catch_up(revision) } if revision != @seen && !@reader&.alive?
          @dataset
        end
      end

      # Reads the database again
      #
      # @return [Dataset]
      def reload!(revision) = keep(read, revision)

      # @param dataset [Dataset]
      # @param revision [Integer] what it was read at, or a later one
      # @return [Dataset]
      def keep(dataset, revision)
        @guard.synchronize do
          @seen    = revision
          @dataset = dataset
        end
      end

      # Waits for a reading that is going on; for tests
      def settle = @reader&.join

      private

      def read = @read.call(@namespace)

      def catch_up(revision)
        fresh = read
        Memory.forget_recalls
        keep(fresh, revision)
      rescue StandardError => e
        HTM.logger.error "HTMseek: the memory could not be read again: #{e.class}: #{e.message}"
      end
    end

    # Dataset itself is extended with this
    module Keeping
      # @param collection [#id, #namespace, #revision]
      # @return [Dataset] see Shelf#current
      def for(collection) = shelves[collection].current(collection.revision)

      # @return [Dataset] read just now
      def reload!(collection) = shelves[collection].reload!(collection.revision)

      # @param namespace [String]
      # @return [Dataset]
      def read(namespace, db = HTM.db) = new(HTM.with_namespace(namespace) { Graph.rows(db) })

      # @return [PerCollection] of Shelf
      def shelves = @shelves
    end
  end
end
