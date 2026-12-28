# frozen_string_literal: true

module Htmseek
  module Settings
    # What the field of one value is, before it is HTML
    #
    # definition - Setting
    # value      - what it holds; nil: empty
    # blank      - String, what leaving it empty means; nil: it must have a value
    class Field < Data.define(:definition, :value, :blank)
      TYPES    = { "integer" => "number", "time" => "time", "string" => "text" }.freeze
      SWITCHES = [ %w[On true], %w[Off false] ].freeze

      # @return [String] a value as a person reads it
      def self.words(value)
        case value
        when true then "On"
        when false then "Off"
        when "" then "empty"
        else value.to_s
        end
      end

      # @return [Symbol] :select, :switch or :input. A switch cannot say "whatever
      #   the installation says", so with a blank it is a list.
      def kind
        case definition.type
        when "choice" then :select
        when "boolean" then blank ? :select : :switch
        else :input
        end
      end

      # @return [Array<Array(String, String)>] label and value of each of a list
      def choices
        own = definition.type == "boolean" ? SWITCHES : definition.choices.map { [ it, it ] }
        blank ? [ [ blank, "" ], *own ] : own
      end

      # @return [Boolean] whether a switch is on
      def on? = %w[true 1].include?(value.to_s)

      # @return [Hash] of an input
      def attributes
        type = definition.type
        { type: TYPES.fetch(type), value:, placeholder: blank, required: blank.nil? && type != "string",
          min: definition.min, max: definition.max }.compact
      end
    end
  end
end
