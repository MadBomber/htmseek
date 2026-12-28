# frozen_string_literal: true

module Htmseek
  module Reading
    # A key that a source listed and that brought no document, as it is remembered
    #
    # what        - "skip": there is nothing to take, "withdrawn": there is nothing any more, "failed": it could not be read, "gone": it was
    #               not there when it was asked for, "doubt": the source cannot say whether it is there
    # reason      - in words
    # stamp       - of the entry then
    # tries       - how often in a row that came out with this stamp
    # next_try_at - until then it is not asked for, unless its stamp is another; nil: that keeps nobody waiting
    class Refused < Value.define(:key, :what, :reason, stamp: nil, tries: 1, next_try_at: nil)
      LOST    = %w[gone withdrawn].freeze
      STEADY  = %w[skip withdrawn].freeze
      FIRST   = 60 * 60           # seconds until the second try; twice as long after each
      LONGEST = 30 * 24 * 60 * 60 # seconds after which everything is tried again, whatever its stamp says
      DAY     = 24 * 60 * 60      # the same for what failed: a fault of the source's plugin may be mended by then

      # @param entry [Entry]
      # @param what [String]
      # @param reason [String]
      # @param before [Refused, nil] what was remembered of its key until now
      # @param now [Time]
      # @return [Refused]
      def self.of(entry, what, reason, before:, now:)
        stamp = entry.stamp
        tries = before&.held_back?(stamp) ? before.tries + 1 : 1
        new(key: entry.key, what:, reason:, stamp:, tries:).put_off(now)
      end

      # @param now [Time]
      # @return [Refused] with the time of its next try; a doubt has none, as it is not asked for then either
      def put_off(now) = what == "doubt" ? self : with(next_try_at: now + wait)

      # Where nothing is to keep, that is so until the stamp is another. Without a
      # stamp nobody can tell, and what failed may work the next time.
      #
      # @return [Integer] seconds
      def wait
        return LONGEST if steady?

        [ FIRST * (2**(tries - 1)), what == "failed" ? DAY : LONGEST ].min
      end

      # @param now [Time]
      # @return [Refused] as if it had never been asked for, when it would be asked for in another way now
      def ended(now) = next_try_at ? with(next_try_at: now, tries: 0) : self

      # @param stamp [String, nil]
      # @return [Boolean] whether it was asked for with that stamp, in vain
      def held_back?(stamp) = !next_try_at.nil? && self.stamp == stamp

      # @param entry [Entry] of the same key
      # @param now [Time]
      # @return [Boolean] whether it is not to be asked for yet
      def waits?(entry, now) = held_back?(entry.stamp) && now < next_try_at

      # @return [Boolean] whether a document that was read before is lost by it
      def lost? = LOST.include?(what)

      # @return [Boolean] whether nothing was there
      def gone? = what == "gone"

      private

      def steady? = STEADY.include?(what) && !stamp.nil?
    end
  end
end
