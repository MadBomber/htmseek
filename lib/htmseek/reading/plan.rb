# frozen_string_literal: true

require_relative "losses"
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
    # new       - Array of Entry to fetch and import, that were never asked for
    # again     - the same of those that were refused and have waited long enough, the longest first
    # changed   - Array of Entry to fetch and compare with what is stored, those asked for longest ago first
    # seen      - Array of Entry that only have their listing written: the
    #             same as before, listed by another source already, or forgotten by a person
    # refused   - Array of Entry that are there and not asked for now, see Refused
    # doubtful  - Array of Entry of which the source cannot say whether they are there:
    #             neither fetched nor lost
    # later     - Array of Entry of known documents that are not looked at in this reading, see Sorting#within:
    #             they are listed, and all that is written down about them stays as it is
    # absent    - Array of Entry that were gone or in doubt before, and still are: nothing is done with them
    # gone      - Array of keys that this source no longer has
    # held      - true when so much is missing that nothing is taken for gone:
    #             a person has to look
    # returned  - Array of Entry whose document a source had forgotten, this one or another:
    #             restore it, once it is really there. Each is in changed or seen as well
    #
    # Writing the listing of an entry in changed, seen, refused or doubtful also clears its gone_at.
    class Plan < Value.define(:new, :changed, :returned, :gone, :held, again: [], seen: [], refused: [], doubtful: [], absent: [], later: [])
      # @param listing [Listing]
      # @param known [Array<Known>] every document of the collection that the source could mean
      # @param refused [Array<Refused>] what is remembered of this source
      # @param now [Time]
      # @param relook [Integer, nil] how many known documents without a stamp are fetched to be compared; nil: all.
      #   The others are in later, and come first the next time
      # @return [Plan]
      def self.for(listing:, known:, refused: [], now: Time.now, relook: nil)
        sorting = Sorting.new(known, refused, now)
        parts   = Hash.new { [] }.merge(listing.entries.uniq(&:key).group_by { sorting.of(it) })
        there   = parts.values_at(:changed, :seen).flatten
        changed, later = sorting.within(sorting.longest_ago(parts[:changed]), relook)

        new(**%i[new seen refused doubtful absent].to_h { [ it, parts[it] ] }, later:, again: sorting.longest_refused(parts[:again]),
            changed:, returned: there.select { sorting.before(it)&.dropped? }, **Losses.of(listing, known).to_h)
      end

      # @return [Array<Entry>] to ask the source for, in turns, so that none of the three waits for all of another
      def to_fetch
        longest, *others = [ new, again, changed ].sort_by { -it.size }
        longest.zip(*others).flatten.compact
      end
    end
  end
end
