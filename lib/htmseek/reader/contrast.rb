# frozen_string_literal: true

module Htmseek
  class Reader
    # What sets some articles apart from the others
    class Contrast
      # Articles that have a thing, here and among the others, of how many
      Share = Data.define(:here, :there, :here_of, :there_of) do
        # @return [Float] how telling the thing is; not above 0 when the others have it as often
        def lift
          inside  = here.fdiv(here_of)
          outside = there.fdiv([ there_of, 1 ].max)
          inside * Math.log2((inside + 0.01) / (outside + 0.01))
        end
      end

      # @param articles [Array<Dataset::Article>] all of them
      def initialize(articles) = @articles = articles

      # What the articles given have more often than the others
      #
      # @param inside [Array<Dataset::Article>]
      # @param field [Symbol] :entity_ids or :tag_ids
      # @return [Array<Array>] id and { here:, there:, here_of:, there_of: } in articles, the most telling first
      def distinctive(inside, field, limit: 10)
        shares(inside, field).map { |id, share| [ share.lift, id, share.to_h ] }.select { it.first.positive? }
                             .max_by(limit) { |lift, id, _| [ lift, -id ] }.map { it.last(2) }
      end

      # @return [Hash{Integer => Share}] of what enough of the articles have
      def shares(inside, field)
        here_of  = inside.size
        there_of = @articles.size - here_of
        least    = here_of > 3 ? 2 : 1
        total    = @articles.flat_map(&field).tally
        inside.flat_map(&field).tally.select { |_, here| here >= least }
              .to_h { |id, here| [ id, Share.new(here:, there: total[id] - here, here_of:, there_of:) ] }
      end
    end
  end
end
