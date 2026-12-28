# frozen_string_literal: true

module Htmseek
  module Caretakers
    # Goes on a team that compares each memory with those nearest to it. HTM does
    # that in one query for all of them, which takes longer than the database
    # allows as soon as there are some thousand. Here it is one query for each
    # batch, the newest memories first, and it ends: after so many memories, or
    # after so many seconds. What was not looked at is told, not passed over.
    module InBatches
      BATCH   = 250
      MOST    = 20_000 # memories
      SECONDS = 180    # after which no other batch is begun

      # The teams of HTM that compare memories
      TEAMS = %w[consolidator contradiction_detector].freeze

      # seen: memories that were compared; of: those that wait to be
      Looked = Data.define(:seen, :of) do
        # @return [Hash] only what the page has to say
        def told = seen < of ? { looked_at: seen, of: } : {}
      end

      # @param slug [String]
      # @param team [HTM::Robots::Team]
      # @return [HTM::Robots::Team] the same
      def self.on(slug, team) = TEAMS.include?(slug) ? team.extend(self) : team

      # @return [Looked, nil] how far it came the last time
      attr_reader :looked

      # @param limit [Integer] memories
      # @return [Array<Hash>] as the team gives them
      def pending(limit)
        ids   = waiting_ids
        ends  = now + SECONDS
        rows  = []
        @looked = Looked.new(seen: 0, of: ids.size)
        ids.first([ limit, MOST ].min).each_slice(BATCH) do |batch|
          break if now > ends

          rows.concat(super(take(batch)))
        end
        rows
      ensure
        @batch = nil
      end

      private

      # @param batch [Array<Integer>] the memories the next query is about
      # @return [Integer] how many
      def take(batch)
        @batch = batch
        batch.size.tap { @looked = looked.with(seen: looked.seen + it) }
      end

      # @return [Array<Integer>] memories that the team has not looked at since they changed, the newest first
      def waiting_ids
        HTM.db[Sequel[:nodes].as(:n)].where(deleted_at: nil, namespace: HTM::Namespace.home).exclude(embedding: nil)
           .where(unreviewed_sql).order(Sequel.desc(:updated_at), Sequel.desc(:id)).select_map(:id)
      end

      # The team asks with this which memories it has to look at
      def unreviewed_sql(table = "n")
        @batch ? Sequel.lit("(? AND #{table}.id IN ?)", super, @batch) : super
      end

      def now = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    end
  end
end
