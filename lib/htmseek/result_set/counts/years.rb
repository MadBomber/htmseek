# frozen_string_literal: true

module Htmseek
  class ResultSet
    class Counts
      # How many documents there are of each year
      class Years
        # @param set [ResultSet]
        # @param place [Place]
        def initialize(set, place)
          @set   = set
          @place = place
        end

        # @return [Hash] by: of HTM#facets
        def question = { time: :year, metadata: { "dated" => { limit: 2 } } }

        # Without the set's own years, so that the bars beside the chosen ones keep their height
        #
        # @return [Hash{Integer => Integer}] year => documents, the earliest first
        def now
          return @set.first[:time] if undated.zero?

          options = { by: { time: :year }, except: %i[time] }
          @now ||= dated.facets(**options)[:time]
        end

        # Asked for with every search, and the same for all of them: kept until the collection changes
        #
        # @return [Hash{Integer => Integer}] the same for the whole collection
        def all = Asking.new(@place).keep(:years) { @set.whole.counts.years.now }

        # @return [Integer] documents of the set that have no date
        def undated = @set.first.values_at(:total, :metadata).then { |total, counts| total - counts.fetch("dated").fetch(true, 0) }

        private

        # HTM gives what has no date the time it was stored. With any years, only what is dated is in the set.
        def dated = @set.narrowed { it.in_years(1..9_999) }
      end
    end
  end
end
