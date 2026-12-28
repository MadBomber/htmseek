# frozen_string_literal: true

module Htmseek
  module Http
    # One request at a time to one server, and a wait between two. Everybody in this
    # process who asks the same server stands in the same line
    class Pace
      # Who is first may ask. `last` is when the last answer came
      Line = Struct.new(:lock, :last)

      # The lines of all servers
      class Lines
        def initialize
          @lines = {}
          @guard = Mutex.new
        end

        # @param server [String]
        # @return [Line]
        def of(server) = @guard.synchronize { @lines[server] ||= Line.new(Mutex.new, nil) }

        def clear = @guard.synchronize { @lines.clear }
      end

      LINES = Lines.new

      # For tests: as if nobody had been asked yet
      def self.forget = LINES.clear

      # @return [Float] seconds on a clock that is never put back
      def self.now = Process.clock_gettime(Process::CLOCK_MONOTONIC)

      # @yieldreturn [Object]
      # @return [Array(Object, Float)] that, and how many seconds it took
      def self.timed
        before = now
        [ yield, now - before ]
      end

      # @return [Numeric] seconds
      attr_reader :pause

      # @param server [String]
      # @param pause [Numeric] seconds between an answer and the next request
      def initialize(server, pause)
        @line  = LINES.of(server)
        @pause = pause
      end

      # @param seconds [Numeric] the least that the server asks for
      def at_least(seconds) = @pause = [ pause, seconds ].max

      # Waits until it may ask, and asks
      # @yieldreturn [Object] the answer
      def turn
        @line.lock.synchronize do
          wait
          yield
        ensure
          @line.last = Pace.now # an answer came, or none
        end
      end

      private

      def wait
        last = @line.last
        rest = last ? last + pause - Pace.now : 0
        sleep(rest) if rest.positive?
      end
    end
  end
end
