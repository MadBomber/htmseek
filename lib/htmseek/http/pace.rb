# frozen_string_literal: true

module Htmseek
  module Http
    # One request at a time to one server, and a wait between two. Everybody in this
    # process who asks the same server stands in the same line
    class Pace
      # Who is first may ask. `last` is when the last answer came, `inside` how many wait
      # or ask, and `pause` the longest that somebody wants between two requests
      Line = Struct.new(:lock, :last, :inside, :pause) do
        # @param now [Float] as Pace.now
        # @return [Boolean] whether nobody would notice that it is gone
        def idle?(now) = inside.zero? && (last.nil? || now - last > [ UNUSED, pause ].max)
      end

      UNUSED = 3_600 # seconds, then a line is forgotten

      # The lines of all servers that were asked lately
      class Lines
        def initialize
          @lines = {}
          @guard = Mutex.new
        end

        # Nobody keeps a line for longer than this, or two could stand in two lines for one server
        # @param server [String]
        # @param pause [Numeric] seconds
        # @yieldparam line [Line] which is not forgotten meanwhile
        # @return [Object] what the block returns
        def stand(server, pause)
          line = enter(server, pause)
          yield line
        ensure
          leave(line) if line
        end

        # @return [Array<String>] the servers that have a line
        def servers = @guard.synchronize { @lines.keys }

        def clear = @guard.synchronize { @lines.clear }

        private

        # Forgets the lines that nobody used for long, and no other
        # @return [Line]
        def enter(server, pause)
          @guard.synchronize do
            now = Pace.now
            @lines.delete_if { |_, line| line.idle?(now) }
            line = @lines[server] ||= Line.new(Mutex.new, nil, 0, 0)
            line.inside += 1
            line.pause = [ line.pause, pause ].max
            line
          end
        end

        def leave(line) = @guard.synchronize { line.inside -= 1 }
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
        @server = server
        @pause  = pause
      end

      # @param seconds [Numeric] the least that the server asks for
      def at_least(seconds) = @pause = [ pause, seconds ].max

      # Waits until it may ask, and asks
      # @yieldreturn [Object] the answer
      def turn
        LINES.stand(@server, pause) do |line|
          line.lock.synchronize do
            wait(line.last)
            yield
          ensure
            line.last = Pace.now # an answer came, or none
          end
        end
      end

      private

      # @param last [Float, nil] when the last answer came
      def wait(last)
        rest = last ? last + pause - Pace.now : 0
        sleep(rest) if rest.positive?
      end
    end
  end
end
