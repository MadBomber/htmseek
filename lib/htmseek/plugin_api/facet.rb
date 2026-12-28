# frozen_string_literal: true

require "date"

module Htmseek
  # A property by which documents are counted and narrowed
  #
  # key     - its name in a document's facets and in HTM's metadata
  # type    - :text, :list (of text), :number, :date or :boolean
  # narrow  - whether it is offered beside the results
  # address - makes the value a link, %s being the value; nil: no link
  # read    - ->(document) { value }, for one that is worked out; nil: document.facets[key]
  class Facet < Data.define(:key, :label, :type, :narrow, :address, :read)
    TYPES = {
      text:    ->(value) { value.is_a?(String) },
      list:    ->(value) { value.is_a?(Array) && value.all?(String) },
      number:  ->(value) { value.is_a?(Integer) || (value.is_a?(Float) && value.finite?) },
      date:    ->(value) { value.instance_of?(Date) },
      boolean: ->(value) { [ true, false ].include?(value) }
    }.freeze

    # Written by the core on every piece of a document
    RESERVED = %w[document_id piece kind source_ids].freeze

    DEFAULTS = { narrow: false, address: nil, read: nil }.freeze

    def initialize(**given) = super(**DEFAULTS, **given)

    # @param document [Document]
    # @return [Object, nil] nil when the document has none
    def value(document) = read ? read.call(document) : document.facets[key]

    # @param value [Object]
    # @return [Boolean] whether it is of the facet's type; nil is no value, and fits
    def fits?(value) = value.nil? || TYPES.fetch(type).call(value)

    # @param value [Object] one that fits its facet
    # @return [Object, nil] as it is stored, a plain JSON value
    def self.stored(value) = value.is_a?(Date) ? value.iso8601 : value

    # @return [Boolean]
    def reserved? = RESERVED.include?(key)

    # @return [Array<String>] what is not possible, in words
    def problems
      [ *("is reserved for the core" if reserved?),
        *("is not lower case letters, digits and _" unless key.to_s.match?(/\A[a-z][a-z0-9_]*\z/)),
        *("has no label" if label.to_s.strip.empty?),
        *("has the unknown type #{type.inspect}" unless TYPES.key?(type)),
        *("has an address without %s" unless address.nil? || address.include?("%s")) ].map { "The facet #{key.inspect} #{it}" }
    end
  end
end
