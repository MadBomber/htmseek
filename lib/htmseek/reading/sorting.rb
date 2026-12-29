# frozen_string_literal: true

module Htmseek
  module Reading
    # Says of each entry of a listing what a reading has to do with it
    class Sorting
      # @param known [Array<Known>]
      # @param refused [Array<Refused>]
      # @param now [Time]
      def initialize(known, refused, now)
        @known, @refused = [ known, refused ].map { |all| all.to_h { [ it.key, it ] } }
        @now = now
      end

      # @param entry [Entry]
      # @return [Known, nil]
      def before(entry) = @known[entry.key]

      # @param entry [Entry]
      # @return [Refused, nil]
      def refusal(entry) = @refused[entry.key]

      # @param entry [Entry]
      # @return [Symbol] :new, :again (new, and refused before), :changed, :seen, :refused, :doubtful or :gone, see
      #   Plan; or :absent: it was gone or in doubt before, and nothing says that it is back
      def of(entry)
        return :gone if entry.gone

        before = before(entry)
        return in_doubt(before) if entry.doubt

        before ? again(entry, before) : first(entry)
      end

      # @param entries [Array<Entry>] of known documents
      # @return [Array<Entry>] those first that were asked for longest ago: else those without a stamp, which are
      #   asked for every time, would use up what one reading may take before the others
      def longest_ago(entries) = entries.each_with_index.sort_by { |entry, at| [ before(entry).asked_at.to_f, at ] }.map(&:first)

      # Of the known documents whose entry has no stamp, only so many are looked at in one reading: nobody can
      # say whether they changed, and a source of thousands would fetch them all every time
      #
      # @param entries [Array<Entry>] of known documents, those first that are looked at first
      # @param limit [Integer, nil] nil: all
      # @return [Array(Array<Entry>, Array<Entry>)] those to fetch, and those that wait for another reading
      def within(entries, limit)
        blank = 0
        entries.partition { limit.nil? || it.stamp || it.document || unsettled?(it) || (blank += 1) <= limit }
      end

      # What was gone, forgotten for it, or answered last that it is gone, is only there again when it was
      # asked for: to let it wait would be to take it for there unasked
      #
      # @param entry [Entry] of a known document
      # @return [Boolean]
      def unsettled?(entry)
        before = before(entry)
        !before.expected? || before.dropped? || !!refusal(entry)&.lost?
      end

      # @param entries [Array<Entry>] that were refused
      # @return [Array<Entry>] those first that might have been asked for longest since
      def longest_refused(entries) = entries.sort_by { refusal(it).next_try_at }

      private

      def in_doubt(before) = before && !before.expected? ? :absent : :doubtful

      # One that is not known
      def first(entry)
        refusal = refusal(entry)
        return refusal.gone? ? :absent : :refused if waits?(entry)

        refusal&.next_try_at ? :again : :new
      end

      # What the source should still have is asked for at every reading while it answers that it is gone, or withdrawn:
      # it is lost then, or so many are that a person has to look
      def again(entry, before)
        return :seen unless before.stale?(entry)
        return :changed unless waits?(entry)
        return :refused unless refusal(entry).lost?

        before.gone ? :absent : :changed
      end

      def waits?(entry) = refusal(entry)&.waits?(entry, @now)
    end
  end
end
