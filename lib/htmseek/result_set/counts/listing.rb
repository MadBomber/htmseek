# frozen_string_literal: true

module Htmseek
  class ResultSet
    class Counts
      # Which of the counted values are shown: the most frequent, and always those
      # that are chosen
      class Listing
        MOST = 100 # of one facet, when somebody asks for all

        attr_reader :limit, :like

        # @param query [Query]
        # @param limit [Integer]
        # @param like [String] only values with this in their text
        def initialize(query, limit:, like: "")
          @query = query
          @limit = limit
          @like  = like.to_s.downcase
        end

        # @return [Integer] as many as have to be asked for: one more tells that there are more, and to
        #   look for a text all have to be there
        def asked = @like.empty? ? limit + 1 : KEPT

        # @param paths [Array<String>] the most frequent tags of a level, as HTM listed them
        # @return [Boolean] whether there may be more tags with the text than these have, and these do not fill the list
        def short?(paths) = paths.size >= KEPT && paths.count { TagPath.label(it).include?(@like) } <= limit

        # @param values [Array<Value>] the most frequent first
        # @param spare [Array<Value>] the chosen ones, for those that are not among the values
        # @return [Hash] values: and more: of a Group
        def pick(values, spare = [])
          values = values.select { it.text.downcase.include?(@like) }
          rest   = values.drop(limit)
          there  = values.map(&:filter)
          shown  = [ *values.first(limit), *rest.select(&:on), *(spare.reject { there.include?(it.filter) } if @like.empty?) ]
          { values: shown, more: rest.any? }
        end

        # @param filter [Query::Filter]
        # @param text [String] for people
        # @return [Value, nil] nil when an address cannot say it, as for a text of a page
        def value(filter, text, count, **more) = (Value.new(text:, count:, filter: filter.to_s, on: @query.has?(filter), **more) if filter.readable?)
      end
    end
  end
end
