# frozen_string_literal: true

module Htmseek
  class Drawing
    # A facet may find the documents of a value itself, such as those of a person under every spelling
    # of the name. What a value of such a facet joins is what it finds, not who has the value stored.
    class Finders
      # @param place [ResultSet::Place]
      # @param drawn [Array<Integer>] the documents of the picture
      def initialize(place, drawn)
        @place = place
        @drawn = drawn
      end

      # @param things [Array<Hash>] the fields of a Shared::Thing and documents:, those that have the value stored
      # @return [Array<Hash>] the same; values that find the same are one, with also: the filters of the others
      def of(things)
        found, stored = things.partition { it[:kind] == :facet && finders.key?(it[:group]) }
        stored + merged(found.filter_map { looked_up(it) })
      end

      private

      # @return [Hash{String => Proc}] by the key of each facet that has one
      def finders = @finders ||= @place.facets.select(&:ids).to_h { [ it.key, it.ids ] }

      # @return [Array(Hash, Array<Integer>), nil] the thing and all that its filter finds; nil: the facet does not know it
      def looked_up(thing)
        group, filter = thing.values_at(:group, :filter)
        ids = finders.fetch(group).call(@place.collection, Query::Filter.read(filter).value, ResultSet::KEPT)
        [ thing, ids.sort ] if ids
      end

      # Two that find the same are spellings of one, unless a document has both: then they are two that
      # are always together, such as two authors of the same papers
      def merged(looked)
        looked.group_by { |thing, ids| [ thing[:group], ids ] }.flat_map { |(_, ids), same| one_each(same.map(&:first), ids) }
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
