# frozen_string_literal: true

require "monitor"
require_relative "tools"

module Htmseek
  module Crew
    # All that happened in a run, in order. Who follows it later gets it from the start.
    #
    # Its lock is that of the whole run: what several robots change at the same
    # time is changed inside #synchronize.
    class Events
      include MonitorMixin

      # @param clock [#elapsed] gives the seconds since the start
      def initialize(clock)
        super()
        @clock  = clock
        @news   = new_cond
        @list   = []
        @closed = false
      end

      # @param name [Symbol]
      # @param payload [Hash]
      def add(name, payload)
        Thread.handle_interrupt(Stopped => :never) do
          synchronize do
            @list << [ name, payload, @clock.elapsed ]
            @news.broadcast
          end
        end
      end

      # Gives every event from the first on, and waits for more until the run is over
      #
      # @param beat [Numeric] seconds of silence after which a :beat is given, so that
      #   whoever writes to a connection notices that nobody is there any more
      # @yieldparam name [Symbol]
      # @yieldparam payload [Hash] with at:, the seconds since the start
      def follow(beat: 2)
        position = 0
        loop do
          fresh = after(position, beat) or return
          give(fresh) { |name, payload| yield name, payload }
          position += fresh.size
        end
      end

      # @return [Array<Array(Symbol, Hash)>] the tool calls and their results
      def steps = @list.filter_map { |name, payload, _| [ name, payload ] if %i[tool tool_result].include?(name) }

      # @return [Array<Hash>] the last report of each robot that has done its part
      def reports
        told = @list.filter_map { |name, payload, _| payload if name == :robot && payload[:state] != "working" }
        told.reverse.uniq { it[:robot] }.reverse
      end

      def closed? = @closed

      # Nothing more will come
      def close
        synchronize do
          @closed = true
          @news.broadcast
        end
      end

      private

      # @return [Array, nil] what came after a position; nothing when patience ran out; nil when that was all
      def after(position, patience)
        synchronize do
          @news.wait(patience) unless @closed || @list.size > position
          fresh = @list[position..]
          fresh unless @closed && fresh.empty?
        end
      end

      def give(fresh)
        yield :beat, {} if fresh.empty?
        fresh.each { |name, payload, at| yield name, { at:, **payload } }
      end
    end
  end
end
