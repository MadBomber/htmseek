# frozen_string_literal: true

module Htmseek
  module Reading
    # A document that the collection has, as the source that is read knows it
    #
    # stamp        - of this source's last listing
    # listed       - whether this source has listed it; false: only another source of the collection has
    # gone         - whether it was gone from this source already
    # forgotten_by - nil, the email of who forgot it, or "source:<id>"
    class Known < Value.define(:key, stamp: nil, listed: true, gone: false, forgotten_by: nil)
      # @return [Boolean] whether a person forgot it: then no source brings it back
      def kept_away? = !forgotten_by.nil? && !forgotten_by.start_with?("source:")

      # @return [Boolean] whether it was forgotten because a source no longer had it: it comes back when one lists it
      def dropped? = !forgotten_by.nil? && !kept_away?

      # @return [Boolean] whether this source should still have it
      def expected? = listed && !gone

      # @param entry [Entry]
      # @return [Boolean] whether it must be fetched to see if its text is another
      def stale?(entry)
        listed && !kept_away? && (stamp.nil? || entry.stamp != stamp)
      end
    end

    # What a reading has to do, worked out from what the source lists and what
    # is known. A pure function; nothing is fetched or written.
    #
    # new       - Array of Entry to fetch and import, up to the limit
    # changed   - Array of Entry to fetch and compare with what is stored
    # seen      - Array of Entry that only have their listing written: the
    #             same as before, listed by another source already, or forgotten by a person
    # gone      - Array of keys that this source no longer has
    # left_over - Array of new Entry beyond the limit
    # held      - true when so much is missing that nothing is taken for gone:
    #             a person has to look
    # returned  - Array of Entry whose document a source had forgotten, this one or another:
    #             restore it. Each is in changed or seen as well
    #
    # Writing the listing of an entry in changed or seen also clears its gone_at.
    class Plan < Value.define(:new, :changed, :seen, :returned, :gone, :left_over, :held)
      ENOUGH = 10 # known documents, from which on a listing may lose too many

      # @param listing [Listing]
      # @param known [Array<Known>] every document of the collection that the source could mean
      # @param limit [Integer, nil] new documents to take now; nil: all
      # @return [Plan]
      def self.for(listing:, known:, limit:)
        gone, there   = listing.entries.uniq(&:key).partition(&:gone)
        fresh, old    = match(there, known)
        changed, seen = old.partition { |entry, before| before.stale?(entry) }.map { |pairs| pairs.map(&:first) }
        returned      = old.select { |_, before| before.dropped? }.map(&:first)
        taken         = fresh.first([ limit, fresh.size ].compact.min)

        new(new: taken, changed:, seen:, returned:, left_over: fresh.drop(taken.size),
            **losses(listing, known.select(&:expected?).map(&:key), gone.map(&:key)))
      end

      # @param entries [Array<Entry>]
      # @param known [Array<Known>]
      # @return [Array(Array<Entry>, Array<Array(Entry, Known)>)] those that are not known, and the others with what is
      def self.match(entries, known)
        before = known.map(&:key).zip(known).to_h
        old, fresh = entries.map { [ it, before[it.key] ] }.partition(&:last)
        [ fresh.map(&:first), old ]
      end

      # @param listing [Listing]
      # @param expected [Array<String>] keys the source had
      # @param gone [Array<String>] keys it says are gone
      # @return [Hash] gone: and held:
      def self.losses(listing, expected, gone)
        entries = listing.entries
        missing = listing.complete ? expected - entries.map(&:key) : []
        held    = missing.any? && (entries.empty? || too_many?(missing.size, expected.size))
        { gone: held ? [] : (expected & gone) + missing, held: }
      end

      # @param missing [Integer]
      # @param expected [Integer]
      # @return [Boolean] whether a disk that is not mounted is likelier than a clean-up
      def self.too_many?(missing, expected) = expected >= ENOUGH && missing * 2 > expected
      private_class_method :match, :losses, :too_many?
    end
  end
end
