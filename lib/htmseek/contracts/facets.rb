# frozen_string_literal: true

module Htmseek
  module Contracts
    # The test supplies:
    #
    #   facets    - Array of Facet
    #   documents - Array of Document, in which every facet has a value at least once
    module Facets
      # @param facet [Facet]
      # @return [Array] its values in the documents
      def values(facet) = documents.map { facet.value(it) }.compact

      def test_facets_are_well_formed
        keys = facets.map(&:key)

        assert_empty facets.flat_map(&:problems)
        assert_equal keys.uniq, keys
      end

      def test_facets_have_a_value_in_some_document
        assert_empty facets.select { values(it).empty? }.map(&:key), "no document has any of these"
      end

      def test_facets_give_values_of_their_type
        assert_empty facets.reject { |facet| values(facet).all? { facet.fits?(it) } }.map(&:key), "these have values of another type"
      end

      def test_facets_survive_json_unchanged
        stored = facets.flat_map { values(it) }.map { Facet.stored(it) }

        assert_equal stored, JSON.parse(JSON.generate(stored))
      end
    end
  end
end
