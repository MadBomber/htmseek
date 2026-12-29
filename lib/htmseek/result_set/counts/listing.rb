# frozen_string_literal: true

module Htmseek
  class ResultSet
    class Counts
      # Which of the counted values are shown: the most frequent, and always those
      # that are chosen
      class Listing
        MOST = 100 # of one facet, when somebody asks for all

        # The order of listed values, wherever they are shown
        #
        # @param values [Array<Value>]
        # @return [Array<Value>] the most frequent first, those of one number by their text as a reader has it
        def self.ranked(values) = values.sort_by { [ -it.count, *it.text.then { |text| [ folded(text), text ] }, it.filter ] }

        # @return [String] without case and accents
        def self.folded(text) = text.unicode_normalize(:nfd).gsub(/\p{Mn}/, "").downcase

        attr_reader :limit, :like

        # @param query [Query]
        # @param limit [Integer]
        # @param like [String] only values with this in their text
        def initialize(query, limit:, like: "")
          @query = query
          @limit = limit
          @like  = like.to_s.downcase
        end

        # HTM orders those of one number in its own way. So all it gives are asked for, and the list is cut here
        #
        # @return [Integer] as many as have to be asked for
        def asked = KEPT

        # @param texts [Array<String>] the most frequent values, as HTM listed them
        # @return [Boolean] whether there may be more with the text than these, and these do not fill the list
        def short?(texts) = texts.size >= KEPT && texts.count { it.downcase.include?(@like) } <= limit

        # @param values [Array<Value>] in any order; the most frequent come first, those of one number by their text
        # @param spare [Array<Value>] the chosen ones, for those that are not among the values
        # @return [Hash] values: and more: of a Group
        def pick(values, spare = [])
          values = Listing.ranked(values.select { it.text.downcase.include?(@like) })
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
