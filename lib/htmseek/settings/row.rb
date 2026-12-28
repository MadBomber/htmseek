# frozen_string_literal: true

module Htmseek
  module Settings
    # One setting as the Settings page shows it
    #
    # definition - Setting
    # value      - what holds now; nil when the environment holds something impossible
    # origin     - :saved, :environment or :default
    # saved      - Store::Saved of a value that somebody saved, else nil
    # problem    - String, what is wrong with what is there
    class Row < Data.define(:definition, :value, :origin, :saved, :problem)
      # @param definition [Setting]
      # @param layers [Layers]
      # @return [Row]
      def self.of(definition, layers)
        value, origin = layers.find(definition)
        saved = layers.saved[definition.key]
        new(definition:, value:, origin:, saved:, problem: saved&.complaint(definition))
      rescue Invalid => e
        new(definition:, value: nil, origin: :environment, saved: nil, problem: "#{definition.env} is not usable: #{e.message}.")
      end

      def key = definition.key

      # @param given [Object] what somebody typed, shown again with what is wrong
      # @return [Row]
      def typed(given, problem) = with(value: given, problem:)
    end
  end
end
