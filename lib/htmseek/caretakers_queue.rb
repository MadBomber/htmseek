# frozen_string_literal: true

require "digest"
require "forwardable"
require "json"
require_relative "caretakers/board"
require_relative "caretakers/in_batches"

module Htmseek
  module Caretakers
    # The cases waiting for each team. Finding them takes seconds (SQL only,
    # no model), so a thread does it, team after team, and the page asks how
    # far it is. What was found is kept until something is applied or
    # someone looks again.
    #
    # HTM::Robots.status counts every memory a team has not read yet. That is
    # 4,098 for the consolidator, of which it asks its robot about a few; the
    # rest it ticks off by itself. So this keeps the two apart.
    class Queue
      extend Forwardable

      # More than there are memories: every case is found
      ALL = 50_000

      # The quick ones first, so that there is something to read while the slow ones look
      ORDER = %w[profile_keeper archivist entity_curator tag_curator consolidator contradiction_detector].freeze

      # See Board
      def_delegators :@found, :status, :page, :case, :drop, :distances

      # @param teams [Hash{String => HTM::Robots::Team}]
      # @param sources [#call] ids of memories => those that have propositions
      # @param namespace [String] where they look
      def initialize(teams, sources: Bounds.method(:sources), namespace: HTM::Namespace.home)
        @teams     = teams
        @sources   = sources
        @namespace = namespace
        @found     = Board.new(teams.keys)
        @thread    = nil
      end

      # Starts looking unless that was done or is going on
      #
      # @return [Queue] self
      def look
        @found.synchronize { start unless @thread }
        self
      end

      # Starts looking although that was done, unless it is going on
      #
      # @return [Queue] self
      def look_again
        @found.synchronize { start unless @thread&.alive? }
        self
      end

      # Waits until all was found; for tests
      def finish = @thread&.join && self

      def ready? = @found.synchronize { !@thread.nil? && !@thread.alive? }

      # Takes away the cases about things that are gone
      #
      # @param slugs [Array<String>] the teams that look at such things: ids of entities and memories may be the same
      # @param gone [Array] ids, or names of tags
      def retire(slugs, gone)
        about_gone = ->(_key, kase) { kase.values_at(:a, :b, :node_id, :other_id).intersect?(gone) }
        slugs.each { drop(it, &about_gone) }
      end

      # Marks a case as looked at, so that the next look leaves it out. The team
      # that looks does it: the tag curator remembers its pairs itself, and
      # only as long as it lives.
      def close(slug, kase)
        @teams.fetch(slug).send(:mark_reviewed, kase)
        closed = self.class.key(slug, kase)
        drop(slug) { |key, _kase| key == closed }
      end

      class << self
        # Leaves out what could only end in retiring an article that has
        # propositions (see Bounds). A pair goes when both are such articles;
        # from a group of old memories only the articles go.
        #
        # @param slug [String]
        # @param rows [Array<Hash>] of Team#pending
        # @param sources [Set<Integer>]
        # @return [Array<Hash>]
        def without_sources(slug, rows, sources) = rows.filter_map { Kinds.of(slug, it).without(sources) }

        # Cases of one team, sorted into those someone has to look at and those that need nothing
        #
        # @param team [HTM::Robots::Team]
        # @param rows [Array<Hash>] of Team#pending
        # @return [Array(Hash{String => Hash}, Integer)]
        def sort(team, rows)
          slug = team.slug
          open = Kinds.named(slug).acts_alone? ? rows : rows.select { team.needs_robot?(it) }
          [ open.to_h { [ key(slug, it), it ] }, rows.size - open.size ]
        end

        # @return [String] the same for the same case
        def key(slug, kase) = Digest::SHA256.hexdigest(JSON.generate([ slug, kase.except(:distance, :similarity) ]))[0, 12]
      end

      # A team that compares goes on from here at the next look
      #
      # @param team [HTM::Robots::Team]
      # @param open [Array<Hash>] the cases somebody has to decide
      # @return [void]
      def self.remember(team, open)
        team.remember(open.to_set { it[:node_id] }) if team.is_a?(InBatches)
      end

      private

      def start
        slugs = @teams.keys
        @found.clear(slugs)
        @thread = Thread.new { HTM.with_namespace(@namespace) { slugs.sort_by { ORDER.index(it) || ORDER.size }.each { look_for(it) } } }
      end

      def look_for(slug)
        @found[slug] = Found.none("looking")
        started = now
        cases, ticked = cases_of(slug)
        @found[slug] = Found.new(state: "ready", cases:, ticked:, seconds: (now - started).round(1), error: nil, looked: looked(slug))
      rescue StandardError => e
        HTM.logger.error "HTMseek: #{slug}: #{e.class}: #{e.message}"
        @found[slug] = Found.none("failed").with(error: e.message)
      end

      # @return [Array(Hash{String => Hash}, Integer)] see .sort
      def cases_of(slug)
        team = @teams.fetch(slug)
        kind = Kinds.named(slug)
        rows = team.pending(ALL)
        kind.distances(rows)&.then { @found.keep_distances(it) }
        rows    = kind.ordered(rows)
        sources = @sources.call(rows.flat_map { kind.new(it).retirable }.uniq)
        Queue.sort(team, Queue.without_sources(slug, rows, sources)).tap { |open, _ticked| Queue.remember(team, open.values) }
      end

      # @return [InBatches::Looked, nil]
      def looked(slug) = @teams.fetch(slug).then { it.looked if it.is_a?(InBatches) }

      def now = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    end
  end
end
