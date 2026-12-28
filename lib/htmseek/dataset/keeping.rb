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

    # The datasets of some documents that were read last
    class Parts
      LAST = 8

      def initialize
        @guard = Monitor.new
        @kept  = {} # the last one used at the end
      end

      # @param key [Object] what it is of
      # @yieldreturn [Dataset] when it is not there
      # @return [Dataset]
      def fetch(key, &)
        slot = @guard.synchronize do
          (@kept.delete(key) || Once.new).tap do |found|
            @kept[key] = found
            @kept.shift if @kept.size > LAST
          end
        end
        slot.keep(:dataset, &)
      end

      def clear = @guard.synchronize { @kept.clear }
    end

    # Dataset itself is extended with this
    module Keeping
      # @return [PerCollection] of Shelf
      SHELVES = PerCollection.new { Shelf.new(it.namespace) }
      PARTS   = Parts.new

      # @param collection [#id, #namespace, #revision]
      # @return [Dataset] see Shelf#current
      def for(collection) = shelves[collection].current(collection.revision)

      # A dataset in which nothing else exists, for whoever may see only these
      #
      # @param collection [#id, #namespace, #revision]
      # @param documents [Array<Integer>] ids
      # @param revision [Integer] of the collection
      # @return [Dataset] the last few are kept
      def part(collection, documents, revision: collection.revision)
        documents = documents.sort
        parts.fetch([ collection.id, revision, documents ]) { read(collection.namespace, documents:) }
      end

      # @return [Dataset] read just now
      def reload!(collection) = shelves[collection].reload!(collection.revision)

      # @param namespace [String]
      # @param domain [Domain] of the collection that has it
      # @param only [Hash] documents: ids of those that are read; all of them otherwise
      # @return [Dataset]
      def read(namespace, db = HTM.db, domain: domain_of(namespace), **only) = new(HTM.with_namespace(namespace) { Graph.rows(db, **only) }, domain:)

      def shelves = SHELVES
      def parts   = PARTS

      private

      # @param namespace [String]
      # @return [Domain] the general one when its own is not installed any more
      def domain_of(namespace) = ::Collection.first(namespace:)&.reading_domain || Core::GENERAL
    end
  end
end
