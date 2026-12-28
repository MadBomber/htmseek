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
        @read   = -> { read.call(namespace) }
        @guard  = Mutex.new
        @kept   = nil # a dataset, and the revision it was read at
        @reader = nil
      end

      # Read on first use. When the memory has changed since, the old one is
      # given until the new one has been read, so that nobody waits for it.
      #
      # @param revision [Integer] of the collection, now
      # @return [Dataset]
      def current(revision)
        @guard.synchronize do
          @kept ||= [ @read.call, revision ]
          dataset, seen = @kept
          @reader = Thread.new { catch_up(revision) } if revision != seen && !@reader&.alive?
          dataset
        end
      end

      # Reads the database again
      #
      # @return [Dataset]
      def reload!(revision) = keep(@read.call, revision)

      # @param dataset [Dataset]
      # @param revision [Integer] what it was read at, or a later one
      # @return [Dataset]
      def keep(dataset, revision)
        @guard.synchronize { @kept = [ dataset, revision ] }
        dataset
      end

      # Waits for a reading that is going on; for tests
      def settle = @reader&.join

      private

      def catch_up(revision)
        fresh = @read.call
        Memory.forget_recalls
        keep(fresh, revision)
      rescue StandardError => e
        HTM.logger.error "HTMseek: the memory could not be read again: #{e.class}: #{e.message}"
      end
    end

    # Dataset itself is extended with this
    module Keeping
      # @return [PerCollection] of Shelf
      SHELVES = PerCollection.new { Shelf.new(it.namespace) }

      # @param collection [#id, #namespace, #revision]
      # @return [Dataset] see Shelf#current
      def for(collection) = shelves[collection].current(collection.revision)

      # @return [Dataset] read just now
      def reload!(collection) = shelves[collection].reload!(collection.revision)

      # @param namespace [String]
      # @param domain [Domain] of the collection that has it
      # @return [Dataset]
      def read(namespace, db = HTM.db, domain: domain_of(namespace)) = new(HTM.with_namespace(namespace) { Graph.rows(db) }, domain:)

      def shelves = SHELVES

      private

      # @param namespace [String]
      # @return [Domain] the general one when its own is not installed any more
      def domain_of(namespace) = ::Collection.first(namespace:)&.reading_domain || Core::GENERAL
    end
  end
end
