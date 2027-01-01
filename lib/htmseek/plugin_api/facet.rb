# frozen_string_literal: true

require "date"

module Htmseek
  # A property by which documents are counted and narrowed
  #
  # key     - its name in a document's facets and in HTM's metadata
  # type    - :text, :list (of text), :number, :date or :boolean
  # narrow  - whether it is offered beside the results, where the stored values are counted: so not with ids or means
  # address - makes the value a link, %s being the value; nil: no link
  # read    - ->(document) { value }, for one that is worked out; nil: document.facets[key]
  # ids     - ->(collection, value, limit) { [document ids] }, for one that finds the documents
  #           of a value itself; nil: those whose stored value is equal
  # means   - ->(collection, value) { [stored values] }, for one whose values stand for several
  #           stored ones, such as the spellings of a name; nil, or none: for itself. HTM then counts and narrows,
  #           however many documents there are. With ids too, those are asked only where means says nothing
  class Facet < Value.define(:key, :label, :type, narrow: false, address: nil, read: nil, ids: nil, means: nil)
    TYPES = {
      text:    ->(value) { value.is_a?(String) },
      list:    ->(value) { value.is_a?(Array) && value.all?(String) },
      number:  ->(value) { value.is_a?(Integer) || (value.is_a?(Float) && value.finite?) },
      date:    ->(value) { value.instance_of?(Date) },
      boolean: ->(value) { [ true, false ].include?(value) }
    }.freeze

    # What values of other types are made into; nil: that is no such value
    CASTS = {
      text:    ->(value) { value.to_s if value.is_a?(Numeric) || value.is_a?(Symbol) },
      list:    ->(value) { [ value ].flatten(1).map { it.is_a?(Numeric) || it.is_a?(Symbol) ? it.to_s : it } unless value.is_a?(Hash) },
      number:  ->(value) { Integer(value, 10, exception: false) || Float(value, exception: false) if value.is_a?(String) },
      date:    ->(value) { value.is_a?(String) ? Date.iso8601(value) : value.to_date if value.is_a?(String) || value.respond_to?(:to_date) },
      boolean: ->(value) { { "true" => true, "false" => false }[value] }
    }.freeze

    # Written by the core on every piece of a document; lacks: the facets it has no value for, and "date" among them
    OF_THE_CORE = %w[document_id piece kind source_ids dated date lacks].freeze
    # Written by HTM into the metadata of a memory
    OF_HTM = %w[enrichment write_gate robot_review cursor speaker].freeze
    RESERVED = [ *OF_THE_CORE, *OF_HTM ].freeze

    # @param document [Document]
    # @return [Object, nil] nil when the document has none
    def value(document) = read ? read.call(document) : document.facets[key]

    # @param value [Object]
    # @return [Boolean] whether it is of the facet's type; nil is no value, and fits
    def fits?(value) = value.nil? || TYPES.fetch(type).call(value)

    # @param value [Object]
    # @return [Object, nil] of the facet's type; nil when it cannot be made into one
    def cast(value)
      return value if fits?(value)

      made = CASTS.fetch(type).call(value)
      made if fits?(made)
    rescue Date::Error
      nil
    end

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
        *("has an address without %s" unless address.nil? || address.include?("%s")),
        *("has a means that is no Proc" unless means.nil? || means.is_a?(Proc)),
        *("is to narrow by and has ids or means: its stored values are counted, and choosing one finds others" if narrow && (ids || means)) ].map { "The facet #{key.inspect} #{it}" }
    end
  end
end
