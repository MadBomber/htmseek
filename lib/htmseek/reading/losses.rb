# frozen_string_literal: true

module Htmseek
  module Reading
    # What a source has no more
    #
    # gone - Array of keys that are lost now
    # held - true when so much is missing that none is taken for gone: a person has to look
    class Losses < Value.define(:gone, :held)
      ENOUGH = 10 # documents, from which on too many of them may be missing

      # What came of asking the source for documents
      #
      # asked  - Array of the keys it was asked for in this reading
      # away   - those of them that had nothing, or nothing any more
      # before - Array of keys that said so in an earlier reading, and were not asked for in this one
      # cut    - whether the reading ended before it had asked for all that the collection has
      class Answers < Value.define(asked: [], away: [], before: [], cut: false)
        # A part says nothing of the whole when it is all that was asked for: then a few are enough
        #
        # @param expected [Array<String>]
        # @return [Boolean] whether more than half of those that were asked for are gone
        def too_many?(expected)
          known = (asked & expected).size
          (cut || known >= ENOUGH) && (away & expected).size * 2 > known
        end
      end

      # It counts everything that is missing, whoever says so: a listing that leaves it
      # out or calls it gone, and the document itself, in this reading or an earlier one.
      #
      # @param listing [Listing]
      # @param known [Array<Known>]
      # @param answers [Answers]
      # @return [Losses]
      def self.of(listing, known, answers = Answers.new)
        expected = known.select(&:expected?).map(&:key)
        lost     = expected & (unlisted(listing, expected) | answers.away)
        missing  = lost | (expected & answers.before)
        held     = missing.any? && (listing.entries.empty? || half?(missing, expected) || answers.too_many?(expected))
        new(gone: held ? [] : lost, held:)
      end

      # @return [Array<String>] keys that the listing calls gone, or leaves out though it has everything. A
      #   key that it has twice, as there and as gone, is there
      def self.unlisted(listing, expected)
        gone, there = listing.entries.partition(&:gone).map { |entries| entries.map(&:key) }
        listing.complete ? expected - there : gone - there
      end

      def self.half?(missing, expected) = expected.size.then { |all| all >= ENOUGH && missing.size * 2 > all }
      private_class_method :unlisted, :half?

      # @return [Losses] when a person has to look at whatever is gone
      def doubted = with(gone: [], held: held || gone.any?)
    end
  end
end
