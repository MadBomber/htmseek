# frozen_string_literal: true

module Htmseek
  module Settings
    # The places where a value of one section may be, and which of them wins
    #
    # own   - Hash of the attached source's own values
    # saved - Hash: key => Store::Saved
    # env   - Hash such as ENV
    class Layers < Data.define(:own, :saved, :env)
      # @param section [String]
      # @param source [Source, nil] the attached source, with its kind and overrides
      # @param store [#rows]
      # @return [Layers]
      def self.for(section, source:, store:, env:)
        new(own: own_of(section, source), saved: store.rows(section), env:)
      end

      # @return [Hash] a source's own values are of the section of its kind only
      def self.own_of(section, source)
        source&.kind == section ? source.overrides.to_h : {}
      end

      # @param definition [Setting]
      # @return [Object] the typed value
      # @raise [Invalid] when it is the environment's turn and it holds something else
      def value(definition) = find(definition).first

      # @return [Array(Object, Symbol)] the value and where it is from: :source, :saved, :environment or :default
      def find(definition)
        key = definition.key
        of_source = fitting(definition, own[key]) if definition.per_source
        return [ of_source, :source ] unless of_source.nil?

        of_table = fitting(definition, saved[key]&.value)
        return [ of_table, :saved ] unless of_table.nil?

        [ definition.value_in(env), from_environment?(definition) ? :environment : :default ]
      end

      private

      def from_environment?(definition) = !env.fetch(definition.env.to_s, "").empty?

      # @return [Object, nil] nil: nothing was given, or it does not fit
      def fitting(definition, given)
        definition.cast(given) unless given.nil?
      rescue Invalid
        nil
      end
    end
  end
end
