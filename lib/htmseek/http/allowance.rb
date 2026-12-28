# frozen_string_literal: true

require "timeout"

module Htmseek
  module Http
    # Seconds that several answers have together, such as those of a chain of redirects.
    # What a client waits for its turn does not count
    class Allowance
      # @param seconds [Numeric]
      def initialize(seconds)
        @left = seconds
      end

      # @yieldreturn [Object]
      # @raise [Timeout::Error] when nothing is left
      def spend(&)
        before = Pace.now
        raise Timeout::Error, "it took too long" unless @left.positive? # Timeout takes 0 for no limit

        Timeout.timeout(@left, &)
      ensure
        @left -= Pace.now - before
      end
    end
  end
end
