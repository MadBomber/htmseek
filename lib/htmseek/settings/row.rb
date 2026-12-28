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
    # shown      - String, what the field held when the page was first shown
    class Row < Data.define(:definition, :value, :origin, :saved, :problem, :shown)
      # @param definition [Setting]
      # @param layers [Layers]
      # @return [Row]
      def self.of(definition, layers)
        value, origin = layers.find(definition)
        saved = layers.saved[definition.key]
        new(definition:, value:, origin:, saved:, problem: saved&.complaint(definition), shown: value.to_s)
      rescue Invalid => e
        new(definition:, value: nil, origin: :environment, saved: nil, problem: "#{definition.env} is not usable: #{e.message}.", shown: "")
      end

      def key = definition.key

      # What somebody typed, shown again. It still counts as changed: shown stays
      # what the field held before they typed.
      #
      # @return [Row]
      def typed(given, problem, shown) = with(value: given, problem:, shown:)
    end
  end
end
