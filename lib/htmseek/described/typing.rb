# frozen_string_literal: true

module Htmseek
  class Described
    # Values of facets, made into what the facets are declared to be
    class Typing
      # What a value of each type is called when it is none
      NAMES = { text: "text", list: "list", number: "number", date: "date", boolean: "yes or no" }.freeze

      # @param declared [Array<Facet>]
      def initialize(declared)
        @facets = declared.to_h { [ it.key, it ] }
      end

      # @param given [Hash{String => Object}]
      # @return [Hash{String => Object}] nil for what cannot be of its type; what nobody declared as it is
      def cast(given) = given.to_h { |key, value| [ key, @facets.key?(key) ? @facets[key].cast(value) : value ] }

      # @param given [Hash{String => Object}]
      # @return [Array(Hash, Array<String>)] the values as they are stored, and what was left out, in words
      def received(given)
        made = cast(given)
        odd  = given.select { |key, value| made[key].nil? && !value.nil? }
        [ made.except(*odd.keys).transform_values { Facet.stored(it) }, odd.map { |key, value| left_out(@facets[key], value) } ]
      end

      private

      def left_out(facet, value) = "#{facet.label} was left out: #{value.inspect.truncate(80)} is no #{NAMES.fetch(facet.type)}."
    end
  end
end
