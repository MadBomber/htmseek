# frozen_string_literal: true

module Htmseek
  class Drawing
    # A facet may find the documents of a value itself, such as those of a person under every spelling
    # of the name. What a value of such a facet joins is what it finds, not who has the value stored.
    class Finders
      CALLS = 100 # of one facet's finder for a drawing

      # @param place [ResultSet::Place]
      # @param drawn [Array<Integer>] the documents of the picture
      # @param calls [Integer] most values of a facet whose finder is asked
      def initialize(place, drawn, calls: CALLS)
        @place = place
        @drawn = drawn
        @calls = calls
      end

      # @param things [Array<Hash>] the fields of a Shared::Thing and documents:, those that have the value stored
      # @return [Array<Hash>] the same; values that find the same are one, with also: the filters of the others.
      #   unasked: true is on those that are shared and that there are no calls for, so that they can be counted
      def of(things)
        things.group_by { it.values_at(:kind, :group) }.flat_map do |(kind, group), same|
          kind == :facet && finders.key?(group) ? merged(looked(same)) + unasked(same) : same
        end
      end

      private

      # @return [Hash{String => Proc}] by the key of each facet that has one
      def finders = @finders ||= @place.facets.select(&:ids).to_h { [ it.key, it.ids ] }

      # Those on two or more of the documents first, then those that may be another spelling of one of them,
      # then the rest, as many as there are calls
      #
      # @param things [Array<Hash>] of one facet
      # @return [Array<Array(Hash, Array<Integer>)>]
      def looked(things)
        held, single = in_turn(things).partition { shared?(it) }
        first = all_looked_up(held.first(@calls))
        near = joined_without(first)
        likely, rest = single.partition { near.include?(it[:documents].first) }
        first + all_looked_up((likely + rest).first([ @calls - held.size, 0 ].max))
      end

      # @return [Array<Hash>] the things in the order in which they are looked up
      def in_turn(things) = things.sort_by { [ -stored_on(it), it[:text] ] }

      # Of those that are on one document only, nobody can say without asking whether they are shared
      #
      # @param things [Array<Hash>] of one facet
      # @return [Array<Hash>]
      def unasked(things) = in_turn(things).select { shared?(it) }.drop(@calls).map { { **it, unasked: true } }

      # @return [Integer] documents of the drawing that have the value stored
      def stored_on(thing) = thing[:documents].size

      def shared?(thing) = stored_on(thing) > 1

      def all_looked_up(things) = things.filter_map { looked_up(it) }

      # @return [Set<Integer>] documents that a value finds and that do not have it stored
      def joined_without(looked) = looked.flat_map { |thing, ids| (@drawn & ids) - thing[:documents] }.to_set

      # @return [Array(Hash, Array<Integer>), nil] the thing and all that its filter finds; nil: the facet does not
      #   know it, or finds more than a search lists, where the click would not lead to a list of all
      def looked_up(thing)
        group, filter = thing.values_at(:group, :filter)
        ids = finders.fetch(group).call(@place.collection, Query::Filter.read(filter).value, ResultSet::KEPT + 1)
        [ thing, ids.sort ] if ids && ids.size <= ResultSet::KEPT
      end

      # Two that find the same are spellings of one, unless a document has both: then they are two that
      # are always together, such as two authors of the same papers
      def merged(looked)
        looked.group_by { |_thing, ids| ids }.flat_map { |ids, same| one_each(same.map(&:first), ids) }
      end

      # @param same [Array<Hash>] things that find the same
      # @return [Array<Hash>] one for each there is among them
      def one_each(same, ids)
        joined = @drawn & ids
        apart(same).map { |first, *others| { **first, documents: joined, also: others.pluck(:filter) } }
      end

      # @return [Array<Array<Hash>>] the things in as few lists as can be, no two of a list on one document; the most stored first
      def apart(things)
        things.sort_by { [ -it[:documents].size, it[:text] ] }.each_with_object([]) do |thing, lists|
          list = lists.find { never_together?(it, thing) }
          list ? list << thing : lists << [ thing ]
        end
      end

      # @return [Boolean] whether no document has the thing and one of these
      def never_together?(held, thing)
        carriers = thing[:documents]
        held.none? { it[:documents].intersect?(carriers) }
      end
    end
  end
end
