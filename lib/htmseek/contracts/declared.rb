# frozen_string_literal: true

module Htmseek
  module Contracts
    # What a source and an enricher have in common: they bring only facets and
    # terms that some plugin declared
    module Declared
      # @return [Array<Vocabulary>] those a term may be of; the registry's unless the test gives them
      def vocabularies = @vocabularies ||= Htmseek.registry.vocabularies

      # @param given [Array<Hash>] facets with their values
      def assert_declared_facets(given)
        declared = facets.map(&:key).zip(facets).to_h
        given.flat_map(&:to_a).each do |key, value|
          facet = declared[key]

          assert facet, "the facet #{key.inspect} is not declared"
          assert facet.fits?(value), "#{value.inspect} is no #{facet.type}, as #{key} must be"
        end
      end

      # @param terms [Array<Term>]
      def assert_declared_vocabularies(terms) = assert_empty(terms.map(&:vocabulary).uniq - vocabularies.map(&:name), "these vocabularies are not declared")
    end
  end
end
