# frozen_string_literal: true

module Htmseek
  module Enriching
    # What an enricher gave a document, as plain JSON values: a Hash with
    # "facets", "terms", "people" and "details", without what it had nothing to say on
    module Gift
      # The lists that are kept among the details of a document
      LISTS = %w[people terms links].freeze

      module_function

      # @param enrichment [Enrichment]
      # @param kind [String] of the document
      # @return [Array(Enrichment, Array<String>)] with facets that are of their types, and what was left out, in words
      def typed(enrichment, kind)
        facets, notes = Described.new.received(kind, enrichment.facets.to_h)
        [ enrichment.with(facets:), notes ]
      end

      # @param enrichment [Enrichment]
      # @return [Hash]
      def plain(enrichment)
        given  = enrichment.to_h.compact
        lists  = given.slice(:people, :terms).transform_values { |list| list.map(&:to_h) }
        facets = given[:facets]&.compact&.transform_values { Facet.stored(it) }
        JSON.parse(JSON.generate({ **given, **lists, facets: }.compact))
      end

      # @param own [Hash] "facets" and "details" of a document
      # @param gave [Hash] see .plain
      # @return [Hash] both together; where both say something, the enricher is right
      def add(own, gave)
        facets, details = own.values_at("facets", "details")
        { "facets"  => facets.merge(gave.fetch("facets", {})),
          "details" => { **details, **gave.fetch("details", {}).except(*LISTS), **lists(details, gave) } }
      end

      # @param details [Hash] of the document
      # @param gave [Hash]
      # @return [Hash] the lists that there is more to say on
      def lists(details, gave)
        { "people" => gave["people"]&.then { people(details["people"].to_a, it) },
          "terms"  => gave["terms"]&.then { (details["terms"].to_a + it).uniq { |term| term.values_at("vocabulary", "code") } } }.compact
      end

      # Who made a document is for its source to say, if it says anything. Then
      # only the places are added.
      #
      # @param own [Array<Hash>] "name" and "places"
      # @param more [Array<Hash>]
      # @return [Array<Hash>]
      def people(own, more)
        return more if own.empty?

        places = more.to_h { it.values_at("name", "places") }
        own.map { |person| person.merge("places" => person["places"].to_a | places.fetch(person["name"], [])) }
      end
    end
  end
end
