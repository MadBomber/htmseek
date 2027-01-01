# frozen_string_literal: true

module Htmseek
  class ResultSet
    # What has to be looked up before HTM can be asked: whose name it is, what is
    # like a document, and what a facet finds itself
    class Found
      # Combinations of stored values that HTM is asked about for one facet: two names of three spellings each are nine
      MOST_MEANT = 100

      # @param query [Query]
      # @param place [Place]
      def initialize(query, place)
        @query = query
        @place = place
      end

      # @return [Hash{Query::Filter => Object}] nil for what nobody knows
      def to_h = @to_h ||= { **names, **likes, **listed.transform_values { it&.first(KEPT) }, **meant }

      # @return [Array<Integer>, nil] the documents like the one that is asked for, the nearest first
      def nearest = likes.values.first

      # @return [Boolean] whether there may be more documents than are found: a facet found more than are used, or a value
      #   stands for more than HTM is asked about and only its own spelling is looked for
      def capped? = listed.values.any? { it && it.size > KEPT } || unmeant.any?

      private

      # One name may be that of several, such as a plant and a person: HTM then takes any of them
      def names
        @names ||= @query.filters_of(:name).to_h do |filter|
          type, name = filter.key, filter.value
          found = HTM::EntityLookup::ByName.new(name, type: (type unless type.empty?)).candidates
          [ filter, found.one? ? found.first.id : (name if found.any?) ]
        end
      end

      # @return [Array<Query::Filter>] those whose stored values are too many, and whose facet finds nothing itself
      def unmeant
        meant
        @unmeant.reject { facet_of(it).ids }
      end

      def likes = @likes ||= @query.filters_of(:like).to_h { [ it, Likeness.of(it.documents.first, @place.collection) ] }

      # One more than are used, which tells that there are more. Not of a value that HTM compares itself, see meant
      def listed
        @listed ||= @query.filters_of(:facet).filter_map do |filter|
          ids = facet_of(filter)&.ids
          [ filter, ids.call(@place.collection, filter.value, KEPT + 1) ] if ids && !meant.key?(filter)
        end.to_h
      end

      # What a value stands for among the stored ones, such as the spellings of a name. HTM compares those itself,
      # so it counts and narrows exactly, however many documents there are. Several values of one facet are asked
      # about as combinations; where those are too many, or nothing is meant, the value is left to the facet's ids,
      # and without those it is taken as it is written
      #
      # @return [Hash{Query::Filter => Matching::Stored}]
      def meant
        @meant ||= begin
          room = Hash.new(MOST_MEANT)
          @unmeant = []
          @query.filters_of(:facet).filter_map do |filter|
            key    = filter.key
            values = facet_of(filter)&.means&.call(@place.collection, filter.value).to_a
            next if values.empty?
            next @unmeant.push(filter) && nil if values.size > room[key]

            room[key] /= values.size
            [ filter, Matching::Stored.new(values:) ]
          end.to_h
        end
      end

      def facet_of(filter) = @place.facets.find { it.key == filter.key }
    end

    # The order of the documents. HTM sorts by how well they match, or the newest first when there is nothing to match.
    # What has no date it takes for as new as its import, so by date the documents are put in order here.
    class Order
      DATE    = Sequel[:date]
      BY_DATE = { newest: [ DATE.desc(nulls: :last), Sequel.desc(:id) ], oldest: [ DATE.asc(nulls: :last), :id ] }.freeze

      # @param query [Query]
      # @param found [Found]
      def initialize(query, found)
        @query = query
        @found = found
      end

      # @return [Boolean] whether there is something that a document matches better than another
      def self.ranked?(query) = query.words? || query.filters_of(:like).any?

      # @param ids [Array<Integer>] in HTM's order
      # @param all [Boolean] whether they are all of the set. By date the first of some would not be the first of all
      # @return [Array<Integer>]
      def of(ids, all:)
        wanted = (@query.sort if all) || (:newest unless self.class.ranked?(@query))
        return dated(ids, wanted) if wanted

        nearest = @found.nearest
        nearest ? nearest & ids : ids
      end

      private

      # Those without a date come last
      def dated(ids, wanted) = HTM.db[:htmseek_documents].where(id: ids).order(*BY_DATE[wanted]).select_map(:id)
    end
  end
end
