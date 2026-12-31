# frozen_string_literal: true

module Htmseek
  module Caretakers
    class Queue
      # What is known of one team's cases. state: waiting, looking, ready or failed.
      # cases: key => what Team#pending returned. ticked: how many need no robot and no change.
      # looked: InBatches::Looked of a team that may not have got to all, else nil
      Found = Data.define(:state, :cases, :ticked, :seconds, :error, :looked) do
        def initialize(looked: nil, **) = super
        def self.none(state = "waiting") = new(state:, cases: {}, ticked: 0, seconds: nil, error: nil)
        def to_h = { state:, waiting: cases.size, ticked:, seconds:, error:, **(looked ? looked.told : {}) }
      end

      # What was found for each team, for several threads
      class Board
        # @return [Array<Float>] how far each memory is from the one most like it
        attr_reader :distances

        # @param slugs [Array<String>] the teams
        def initialize(slugs)
          @guard     = Monitor.new
          @distances = []
          @found     = {}
          clear(slugs)
        end

        # Lets no other thread at the board while the block runs
        def synchronize(&) = @guard.synchronize(&)

        # Nothing is known of the teams any more, except how far memories are apart
        def clear(slugs) = synchronize { slugs.each { @found[it] = Found.none } }

        # @return [Found, nil]
        def [](slug) = synchronize { @found[slug] }

        def []=(slug, found)
          synchronize { @found[slug] = found }
        end

        def keep_distances(found) = @distances = found

        # @return [Hash{String => Hash}] see Found#to_h
        def status = synchronize { @found.transform_values(&:to_h) }

        # @return [Array<Array(String, Hash)>] key and case
        def page(slug, offset, limit) = synchronize { @found.fetch(slug).cases.to_a[offset, limit] || [] }

        # @return [Hash, nil]
        def case(slug, key) = self[slug]&.cases&.[](key)

        # Takes away the cases the block is true for
        def drop(slug, &)
          synchronize do
            found = @found[slug]
            @found[slug] = found.with(cases: found.cases.reject(&))
          end
        end
      end
    end
  end
end
