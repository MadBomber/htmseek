# frozen_string_literal: true

module Htmseek
  module Caretakers
    # Goes on a team that compares each memory with those nearest to it. HTM does
    # that in one query for all of them, which takes longer than the database
    # allows as soon as there are some thousand. Here it is one query for each
    # batch, the newest memories first, and it ends: after so many memories, or
    # after so many seconds.
    #
    # A look that did not get to all of them notes which it compared, so that the
    # next one goes on behind them. The look that reaches the end forgets the
    # notes, and the one after it starts over. A note is void when its memory
    # changes. The notes are kept here, as long as the server runs, and not in
    # the memories: the page promises that nothing changes until somebody applies it.
    module InBatches
      BATCH   = 250
      FEW     = 10     # memories in a batch without the index, see #near
      MOST    = 20_000 # memories
      SECONDS = 180    # after which no other batch is begun

      # The teams of HTM that compare memories
      TEAMS = %w[consolidator contradiction_detector].freeze

      # at: when the look began; open: whether there is a case for somebody
      Note = Data.define(:at, :open)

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
        ids  = waiting_ids
        ends = now + SECONDS
        rows = []
        begin_look(ids.size)
        ids.first([ limit, MOST ].min).each_slice(BATCH) do |batch|
          break if now > ends

          near(batch, ends) { |part| rows.concat(super(take(part))) }
        end
        rows
      ensure
        @batch = nil
      end

      # Leaves the notes for the next look, or forgets them all when this one reached the end
      #
      # @param open [Set<Integer>] memories with a case for somebody: they are looked at again, after those nobody has compared
      # @return [void]
      def remember(open)
        fresh = waiting.reject { |id, changed| noted(id, changed) }.keys
        return @notes = {} if (fresh - @taken).empty?

        @notes = { **notes, **@taken.to_h { [ it, Note.new(at: @began, open: open.include?(it)) ] } }
      end

      private

      # @param count [Integer] memories that wait
      def begin_look(count)
        @began  = Time.now
        @taken  = []
        @looked = Looked.new(seen: 0, of: count)
      end

      # With some ten thousand memories PostgreSQL may think it cheaper to measure
      # the distance to every one of them and to sort those than to ask the index of
      # the vectors, and is wrong: 19 seconds for a batch instead of less than one.
      # So it is made to ask the index, unless that does not see what is there: the
      # look would end with nothing found. Then each memory is measured, a few in
      # one query, so that it ends before HTM's time for a query is up and the look
      # can stop in between.
      #
      # @param batch [Array<Integer>] memories
      # @param ends [Float] when no other query is begun
      # @yieldparam part [Array<Integer>] those for one query
      def near(batch, ends)
        Memory::VectorIndex.trusted(batch) do |sees|
          next Memory::VectorIndex.with(enable_sort: "off") { yield batch } if sees

          batch.each_slice(FEW) { |few| now > ends ? break : yield(few) }
        end
      end

      # @param batch [Array<Integer>] the memories the next query is about
      # @return [Integer] how many
      def take(batch)
        @batch = batch
        @taken.concat(batch)
        batch.size.tap { @looked = looked.with(seen: looked.seen + it) }
      end

      # @return [Hash{Integer => Note}] of the memories that the looks before this one compared
      def notes = @notes ||= {}

      # @return [Hash{Integer => Time}] memories that nobody has decided about since they changed, and when that was; the newest first
      def waiting
        HTM.db[Sequel[:nodes].as(:n)].where(deleted_at: nil, namespace: HTM::Namespace.home).exclude(embedding: nil).where(unreviewed_sql)
           .order(Sequel.desc(:updated_at), Sequel.desc(:id)).select_hash(:id, :updated_at)
      end

      # @return [Array<Integer>] those to compare: first those that no look has, then those with a case. What a look has cleared is left out
      def waiting_ids
        compared, fresh = waiting.map { |id, changed| [ id, noted(id, changed) ] }.partition(&:last)
        (fresh + compared.select { |_id, note| note.open }).map(&:first)
      end

      # @return [Note, nil] nil also when the memory changed after it
      def noted(id, changed) = notes[id]&.then { it if it.at >= changed }

      # The team asks with this which memories it has to look at
      def unreviewed_sql(table = "n")
        @batch ? Sequel.lit("(? AND #{table}.id IN ?)", super, @batch) : super
      end

      def now = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    end
  end
end
