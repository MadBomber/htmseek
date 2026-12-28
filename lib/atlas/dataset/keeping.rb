# frozen_string_literal: true

module Atlas
  class Dataset
    # Keeps the dataset that was read last and reads it again when the memory
    # has changed. Dataset itself is extended with it, so it is Dataset.current.
    module Keeping
      # Says which state the memory is in: a number that another process raises
      # when it has stored something. nil: nobody else writes.
      # @return [#call, nil]
      attr_accessor :revision

      # Read on first use. When the memory has changed since, the old one is
      # given until the new one has been read, so that nobody waits for it.
      #
      # @return [Dataset]
      def current
        now = revision&.call
        @guard.synchronize do
          @current ||= read.tap { @seen = now }
          @reader = Thread.new { catch_up(now) } if now != @seen && !@reader&.alive?
          @current
        end
      end

      # Reads the database again
      # @return [Dataset]
      def reload!
        now = revision&.call
        keep(read, now)
      end

      # Waits for a reading that is going on; for tests
      def settle = @reader&.join

      # @return [Dataset]
      def read(db = HTM.db) = new(PubmedGraph.rows(db))

      private

      # @param now [Object] the revision +fresh+ was read at, or a later one
      # @return [Dataset]
      def keep(fresh, now)
        @guard.synchronize do
          @seen    = now
          @current = fresh
        end
      end

      def catch_up(now)
        fresh = read
        Memory.forget_recalls
        keep(fresh, now)
      rescue StandardError => e
        HTM.logger.error "Atlas: the memory could not be read again: #{e.class}: #{e.message}"
      end
    end
  end
end
