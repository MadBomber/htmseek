# frozen_string_literal: true

require_relative "refused"
require_relative "sorting"

module Htmseek
  module Reading
    # A document that the collection has, as the source that is read knows it
    #
    # stamp        - of this source's last listing
    # listed       - whether this source has listed it; false: only another source of the collection has
    # gone         - whether it was gone from this source already
    # forgotten_by - nil, the email of who forgot it, or "source:<id>"
    # asked_at     - when this source was asked for it last
    class Known < Value.define(:key, stamp: nil, listed: true, gone: false, forgotten_by: nil, asked_at: nil)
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
    # new       - Array of Entry to fetch and import: up to the limit those never asked for,
    #             and up to as many again of those that were refused and have waited long enough
    # changed   - Array of Entry to fetch and compare with what is stored, those asked for longest ago first
    # seen      - Array of Entry that only have their listing written: the
    #             same as before, listed by another source already, or forgotten by a person
    # refused   - Array of Entry that are there and not asked for now, see Refused
    # doubtful  - Array of Entry of which the source cannot say whether they are there:
    #             neither fetched nor lost
    # absent    - Array of Entry that were gone or in doubt before, and still are: nothing is done with them
    # gone      - Array of keys that this source no longer has
    # left_over - Array of new Entry beyond the limit
    # held      - true when so much is missing that nothing is taken for gone:
    #             a person has to look
    # returned  - Array of Entry whose document a source had forgotten, this one or another:
    #             restore it. Each is in changed, seen or refused as well
    #
    # Writing the listing of an entry in changed, seen, refused or doubtful also clears its gone_at.
    class Plan < Value.define(:new, :changed, :returned, :gone, :left_over, :held, seen: [], refused: [], doubtful: [], absent: [])
      ENOUGH = 10 # known documents, from which on a listing may lose too many

      # What a source has no more. gone and held: as in Plan
      Losses = Data.define(:gone, :held) do
        # @return [Losses] of a source that may only look elsewhere now: a person is to look, whatever is gone
        def doubted = with(gone: [], held: held || gone.any?)
      end

      # @param listing [Listing]
      # @param known [Array<Known>] every document of the collection that the source could mean
      # @param limit [Integer, nil] new documents to take now; nil: all
      # @param refused [Array<Refused>] what is remembered of this source
      # @param now [Time]
      # @return [Plan]
      def self.for(listing:, known:, limit:, refused: [], now: Time.now)
        sorting = Sorting.new(known, refused, now)
        parts   = Hash.new { [] }.merge(listing.entries.uniq(&:key).group_by { sorting.of(it) })
        there   = parts.values_at(:changed, :seen, :refused).flatten

        new(**taken(parts, sorting, limit), **parts.slice(:seen, :doubtful, :absent), changed: longest_ago(parts[:changed], sorting),
            returned: there.select { sorting.before(it)&.dropped? }, **losses(listing, known).to_h)
      end

      # @param entries [Array<Entry>] of known documents
      # @return [Array<Entry>] else those without a stamp, which are asked for every time, would use up what one reading may take before the others
      def self.longest_ago(entries, sorting) = entries.each_with_index.sort_by { |entry, at| [ sorting.before(entry).asked_at.to_f, at ] }.map(&:first)

      # What was refused has places of its own, so that neither keeps the other from being read
      #
      # @param parts [Hash{Symbol => Array<Entry>}]
      # @param sorting [Sorting]
      # @param limit [Integer, nil]
      # @return [Hash] new:, left_over: and refused:
      def self.taken(parts, sorting, limit)
        fresh = parts[:new]
        again = parts[:again].sort_by { sorting.refusal(it).next_try_at }
        first, more = [ fresh, again ].map { |entries| entries.first([ limit, entries.size ].compact.min) }
        { new: first + more, left_over: fresh.drop(first.size), refused: parts[:refused] + again.drop(more.size) }
      end

      # What the source says itself is gone, in any listing. What only a complete one
      # shows by leaving it out, and what was not there when it was asked for, may be
      # the fault of the source when it is too much.
      #
      # @param listing [Listing]
      # @param known [Array<Known>]
      # @param vanished [Array<String>] keys that were listed, and had nothing when they were asked for
      # @return [Losses]
      def self.losses(listing, known, vanished = [])
        entries  = listing.entries
        expected = known.select(&:expected?).map(&:key)
        said     = expected & entries.select(&:gone).map(&:key)
        missing  = (listing.complete ? expected - entries.map(&:key) : []) | (expected & vanished)
        lost     = said | missing
        held     = missing.any? && (entries.empty? || too_many?(missing.size, expected.size))
        Losses.new(gone: held ? [] : lost, held:)
      end

      # @param missing [Integer]
      # @param expected [Integer]
      # @return [Boolean] whether a disk that is not mounted is likelier than a clean-up
      def self.too_many?(missing, expected) = expected >= ENOUGH && missing * 2 > expected
      private_class_method :longest_ago, :taken, :too_many?

      # @return [Array<Entry>] new and changed ones in turns, so that neither waits for all of the other
      def to_fetch
        short, long = [ new, changed ].sort_by(&:size)
        long.zip(short).flatten.compact
      end
    end
  end
end
