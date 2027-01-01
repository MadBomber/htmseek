# frozen_string_literal: true

require "time"

module Htmseek
  module Http
    # How long a server wants to be left alone, as its header Retry-After says: in seconds, or as a date
    module RetryAfter
      LONGEST = 30 * 24 * 60 * 60 # seconds; what asks for more is taken for that, or one odd answer would end a source for good

      # @param value [String, nil] of the header
      # @param now [Time]
      # @return [Integer, nil] seconds; nil when it says nothing that can be read, or a time that is over
      def self.seconds(value, now: Time.now)
        value = value.to_s.strip
        wait  = value.match?(/\A\d+\z/) ? value.to_i : (Time.httpdate(value) - now).ceil
        [ wait, LONGEST ].min if wait.positive?
      rescue ArgumentError # no date
        nil
      end
    end
  end
end
