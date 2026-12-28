# frozen_string_literal: true

module Htmseek
  module Memory
    # Whether the index of the vectors (HNSW) can be believed. It is a graph that is
    # entered at one point, and that point may be cut off from the rest: by many
    # memories with one vector, also those of a transaction that was taken back, or by
    # many changes of one memory. A question then finds little or nothing, whatever
    # hnsw.ef_search and hnsw.iterative_scan are, and nothing says so. VACUUM mends the
    # graph when the many are gone. The index is one for all collections, and the
    # collection is chosen afterwards: so it also finds too few of a collection beside
    # another whose memories are alike, with nothing torn, and nothing mends that. It
    # was measured with 30 memories beside 3,000, far below hnsw.max_scan_tuples; the
    # reasons are known in part only (DECISIONS.md).
    module VectorIndex
      NEAR  = 25  # for each memory: itself, and those of its own document that a comparison leaves out, are among them
      QUIET = 300 # seconds in which the log is not told again
      BLIND = "HTMseek: the index of the vectors finds less than there is, and was not used, which takes longer. " \
              "After many memories were changed or taken back, VACUUM nodes mends it; if this stays, REINDEX INDEX CONCURRENTLY idx_nodes_embedding. " \
              "For a small collection beside another whose memories are alike it is no fault, and what was found is right."

      # The memories for which the index finds fewer than there are. Without a sort
      # only the index can answer.
      SQL = <<~SQL
        SELECT count(*) FROM nodes node
        CROSS JOIN LATERAL (SELECT count(*) AS found FROM (
          SELECT 1 FROM nodes other WHERE other.namespace = node.namespace AND other.deleted_at IS NULL AND other.embedding IS NOT NULL
          ORDER BY node.embedding <=> other.embedding LIMIT :near) nearest) seen
        CROSS JOIN LATERAL (SELECT count(*) AS there FROM (
          SELECT 1 FROM nodes other WHERE other.namespace = node.namespace AND other.deleted_at IS NULL AND other.embedding IS NOT NULL
          LIMIT :near) any_of_them) all_of_them
        WHERE node.id IN :ids AND node.embedding IS NOT NULL AND seen.found < all_of_them.there
      SQL

      module_function

      # Asks with the index when it can be believed, and else without it, which takes longer
      #
      # @param ids [Array<Integer>] the memories whose neighbours are wanted
      # @param wanted [Integer] how many of each, with those that are left out afterwards
      # @yieldparam sees [Boolean]
      def trusted(ids, wanted: NEAR)
        return yield(true) if sees?(ids, wanted:)

        tell
        without { yield(false) }
      end

      # @param ids [Array<Integer>]
      # @param wanted [Integer]
      # @return [Boolean] whether the index finds as many as there are near each of them
      def sees?(ids, wanted: NEAR)
        ids.empty? || with(enable_sort: "off", enable_indexscan: "on") { HTM.db.fetch(SQL, ids:, near: wanted).single_value.zero? }
      end

      # Warns in the log, but not for each of the many questions of one look
      #
      # @param now [Float] seconds
      # @return [void]
      def tell(now: Process.clock_gettime(Process::CLOCK_MONOTONIC))
        return if @told && now - @told < QUIET

        @told = now
        HTM.logger.warn BLIND
      end

      # Nearest is then what a comparison with each memory says
      def without(&) = with(enable_sort: "on", enable_indexscan: "off", &)

      # @param settings [Hash{Symbol => String}] of PostgreSQL's planner, for the time of the block
      def with(**settings)
        HTM.db.transaction(savepoint: true) do
          before = current(settings.keys)
          set(settings)
          yield.tap { set(before) }
        end
      end

      # @param names [Array<Symbol>]
      # @return [Hash{Symbol => String}]
      def current(names) = names.to_h { [ it, HTM.db.fetch("SHOW #{it}").single_value ] }

      # @param values [Hash{Symbol => String}] until the transaction ends
      def set(values) = values.each { |name, value| HTM.db.run("SET LOCAL #{name} = #{value}") }
    end
  end
end
