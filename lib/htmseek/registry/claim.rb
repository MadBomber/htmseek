# frozen_string_literal: true

module Htmseek
  class Registry
    # Something that was registered, and the gem that did it
    Claim = Data.define(:thing, :gem) do
      # @return [String] of a facet
      def type = thing.type.to_s

      # Of a vocabulary
      def name    = thing.name
      def prefix  = thing.prefix
      def open?   = thing.open
      # @return [Array] where its tags are filed, and whether any term is one
      def placing = [ prefix, open? ]

      # @return [String, nil] of tables, when the other's could be mistaken for them
      def clash(other)
        theirs = other.thing
        "The table prefix #{thing.prefix.inspect} of #{gem} overlaps with #{theirs.prefix.inspect} of #{other.gem}" if thing.overlaps?(theirs)
      end

      # @return [String, nil] of vocabularies, when one is open and the tags of the other could be mistaken for its own
      def shares(other)
        mine, its = prefix, other.prefix
        return unless (open? || other.open?) && (TagPath.within?(mine, its) || TagPath.within?(its, mine))

        "The prefix #{mine.inspect} of the vocabulary #{name.inspect} of #{gem} overlaps with #{its.inspect} of #{other.name.inspect} of #{other.gem}. One of them is open, so its tags could not be told apart"
      end
    end
  end
end
