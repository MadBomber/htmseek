# frozen_string_literal: true

module Htmseek
  module Health
    # The published lists a collection is measured by. The database has those of
    # every domain; the others are no business of this collection.
    #
    # vocabularies: Array<Vocabulary>; authorities: name => title
    Lists = Data.define(:vocabularies, :authorities) do
      # @param ground [Hash] domain: and kinds:, see Collection#ground
      # @return [Lists]
      def self.of(ground)
        registry = Htmseek.registry
        domain   = registry.domain(ground[:domain]) || Core::GENERAL
        new(vocabularies: registry.vocabularies_for(**ground), authorities: domain.authorities)
      end

      def self.none = new(vocabularies: [], authorities: {})

      # @param counts [Hash{String => Integer}] records of each stored authority, by its name
      # @return [Hash{String => Integer}] of those of the domain, by title
      def titled(counts) = counts.select { |name, _count| authorities.key?(name) }.transform_keys(authorities)

      # @return [Array<String>]
      def names = vocabularies.map(&:name)

      # @return [String, nil] "Beds", or several joined
      def title = vocabularies.map(&:title).then { it.join(" and ") if it.any? }
    end
  end
end
