# frozen_string_literal: true

module Htmseek
  module Reading
    # A key that a source listed and that brought no document, as it is remembered
    #
    # what        - "skip": there is nothing to keep, "failed": it could not be read, "gone": it was
    #               not there when it was asked for, "doubt": the source cannot say whether it is there
    # reason      - in words
    # stamp       - of the entry then
    # tries       - how often in a row that came out with this stamp
    # next_try_at - until then it is not asked for, unless its stamp is another; nil: that keeps nobody waiting
    class Refused < Value.define(:key, :what, :reason, stamp: nil, tries: 1, next_try_at: nil)
      FIRST   = 60 * 60           # seconds until the second try; twice as long after each
      LONGEST = 30 * 24 * 60 * 60 # seconds after which everything is tried again, whatever its stamp says

      # @param entry [Entry]
      # @param what [String]
      # @param reason [String]
      # @param before [Refused, nil] what was remembered of its key until now
      # @param now [Time]
      # @return [Refused]
      def self.of(entry, what, reason, before:, now:)
        stamp = entry.stamp
        tries = before&.held_back?(stamp) ? before.tries + 1 : 1
        wait  = wait(what, stamp, tries)
        new(key: entry.key, what:, reason:, stamp:, tries:, next_try_at: wait && (now + wait))
      end

      # Where nothing is to keep, that is so until the stamp is another. Without a
      # stamp nobody can tell, and what failed may work the next time.
      #
      # @return [Integer, nil] seconds
      def self.wait(what, stamp, tries)
        return if what == "doubt"

        what == "skip" && stamp ? LONGEST : [ FIRST * (2**(tries - 1)), LONGEST ].min
      end

      # @param stamp [String, nil]
      # @return [Boolean] whether it was asked for with that stamp, in vain
      def held_back?(stamp) = !next_try_at.nil? && self.stamp == stamp

      # @param entry [Entry] of the same key
      # @param now [Time]
      # @return [Boolean] whether it is not to be asked for yet
      def waits?(entry, now) = held_back?(entry.stamp) && now < next_try_at

      # @return [Boolean]
      def gone? = what == "gone"
    end
  end
end
