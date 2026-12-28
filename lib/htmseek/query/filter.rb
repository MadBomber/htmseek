# frozen_string_literal: true

module Htmseek
  class Query
    # One thing that narrows a search
    #
    # kind  - :facet, :term, :name, :like or :only
    # key   - of the facet, or the type of the name; "" for the others, and for a name of any type
    # value - String, as in the address
    class Filter < Value.define(:kind, :key, :value)
      LONGEST = 500
      # The most documents of one "only"
      MOST_DOCUMENTS = 100

      NUMBER = /[1-9]\d{0,17}/
      # What may stand between the dots
      KEYS = { facet: /\A[a-z][a-z0-9_]*\z/, term: /\A\z/, name: /\A[\p{L}\p{N}_]*\z/, like: /\A\z/, only: /\A\z/ }.freeze
      # What may stand behind them, where not everything may
      VALUES = { like: /\A#{NUMBER}\z/, only: /\A#{NUMBER}(-#{NUMBER}){0,#{MOST_DOCUMENTS - 1}}\z/ }.freeze

      # @param text [String] "kind.key.value"; the value may have dots
      # @return [Filter]
      # @raise [Query::Malformed]
      def self.read(text)
        kind, key, value = text.split(".", 3)
        filter = new(kind: kind.to_s.to_sym, key: key.to_s, value: value.to_s)
        return filter if filter.readable?

        raise Malformed, "The filter \"#{text[0, 80]}\" cannot be read."
      end

      # @return [String] as in the address, before it is escaped
      def to_s = "#{kind}.#{key}.#{value}"

      # @return [Boolean]
      def like? = kind == :like

      # @return [Boolean] whether it stands for a list of documents by its kind
      def lists? = %i[like only].include?(kind)

      # @return [Object, nil] what it stands for by itself; nil: that has to be looked up
      def plain = { term: value, only: (documents if kind == :only) }[kind]

      # @return [Array<Integer>] the documents a "like" or an "only" names
      def documents = value.split("-").map { Integer(it, 10) }

      # @return [Boolean]
      def readable?
        KEYS.key?(kind) && KEYS[kind].match?(key) && value.length.between?(1, LONGEST) && VALUES.fetch(kind, //).match?(value)
      end
    end
  end
end
