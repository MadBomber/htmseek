# frozen_string_literal: true

module Htmseek
  # Stored documents by the facets that are declared for their kind. A facet
  # that is worked out needs the whole document, so each is made into what its
  # plugin gave: see Facet#value.
  class Described
    # What the views do not list: it has numbers of sources, not names
    UNSAID = %w[source].freeze

    # What a value of each type is called when it is none
    NAMES = { text: "text", list: "list", number: "number", date: "date", boolean: "yes or no" }.freeze

    # What a stored document need not say
    UNKNOWN = { key: nil, text: "", address: nil, date: nil, facets: {}, details: {}, source_ids: [] }.freeze

    # What Htmseek::Document and the facets need of a stored document.
    #
    # key - its name in its source; facets, details - Hash as they are stored; source_ids - Array<Integer>
    Row = Data.define(:kind, :key, :title, :text, :address, :date, :facets, :details, :source_ids) do
      def initialize(**given) = super(**UNKNOWN, **given.compact)

      # @param text [String]
      # @param title [String]
      # @return [String] the text without the title, when that is its first line
      def self.below(title, text) = text == title ? "" : text.delete_prefix("#{title}\n").strip

      # @return [String] the text without the title it may begin with
      def body = self.class.below(title, text)

      # @return [Array<Person>]
      def people = details["people"].to_a.map { Person.new(name: it["name"], places: it["places"].to_a) }

      # @param key [String]
      # @param type [Class] what each is made into
      # @return [Array<Term, Link>]
      def made(key, type) = details[key].to_a.map { type.new(**it.transform_keys(&:to_sym)) }

      # @param given [Hash] its facets, each of its type: JSON has dates as text
      # @return [Document] as its source gave it, and with the core's source_ids
      def document(given = facets)
        Document.new(title:, text:, address:, date:, facets: { **given, "source_ids" => source_ids }, people:,
                     terms: made("terms", Term), links: made("links", Link), details:)
      end
    end

    # @param rows [Hash{Symbol => Array<Hash>}] see Graph.rows
    # @return [Hash{Integer => Row}] each document by its id
    def self.rows(rows)
      sources = rows[:listings].group_by { it[:document_id] }.transform_values { |list| list.map { it[:source_id] } }
      rows[:documents].to_h do |row|
        id = row[:id]
        [ id, Row.new(**row.except(:id), source_ids: sources.fetch(id, [])) ]
      end
    end

    # @param registry [Registry]
    def initialize(registry: Htmseek.registry)
      @told     = Set.new
      @declared = Hash.new { |known, kind| known[kind] = registry.facets_for(kinds: [ kind ]) }
    end

    # @param kind [String] of a source
    # @return [Array<Facet>] those that its documents may have
    def declared(kind) = @declared[kind]

    # Every facet that has a value, as it is stored: those the source gave, and
    # those that are worked out. What is no value of its type counts as none, so
    # that one of them does not take a whole collection from the views.
    #
    # @param row [Row]
    # @return [Hash{String => Object}]
    def facets(row)
      declared, given = declared(row.kind), row.facets
      document = row.document(declared.reduce(given) { |all, facet| all.key?(facet.key) ? { **all, facet.key => facet.cast(all[facet.key]) } : all })
      declared.to_h { [ it.key, Facet.stored(value(it, document)) ] }.reject { |_key, value| value.nil? || value == [] }
    end

    # The facets that a source or an enricher brings, to be stored
    #
    # @param kind [String]
    # @param given [Hash{String => Object}]
    # @return [Array(Hash, Array<String>)] those that are what they are declared to be, or can be made
    #   into it, and those that nobody declared; and what was left out, in words
    def received(kind, given)
      declared = declared(kind).to_h { [ it.key, it ] }
      made     = given.to_h { |key, value| [ key, declared.key?(key) ? declared[key].cast(value) : value ] }
      odd      = given.keys.select { made[it].nil? && !given[it].nil? }
      [ made.except(*odd).transform_values { Facet.stored(it) }, odd.map { left_out(declared[it], given[it]) } ]
    end

    # Where a document appeared, in one word beside its title: a court, a
    # room. It is the first facet of a single text to narrow by.
    #
    # @param facets [Hash] see #facets
    # @return [String, nil]
    def venue(kind, facets) = declared(kind).find { it.type == :text && it.narrow }&.then { facets[it.key] }

    # The facets as somebody reads them
    #
    # @param facets [Hash] see #facets
    # @return [Array<Hash>] key:, label: and values: [{ text:, address: }], the address nil for what is no link
    def said(kind, facets)
      declared(kind).reject { UNSAID.include?(it.key) }.filter_map do |facet|
        key, label = facet.to_h.values_at(:key, :label)
        values = [ facets[key] ].flatten.compact
        { key:, label:, values: values.map { { text: words(it), address: address(facet, it) } } } unless values.empty?
      end
    end

    private

    # A plugin's own code; what breaks in it is told once for each facet
    def value(facet, document)
      facet.cast(facet.value(document))
    rescue StandardError => e
      key = facet.key
      HTM.logger.warn "HTMseek: the facet #{key} could not be worked out: #{e.class}: #{e.message}" if @told.add?(key)
      nil
    end

    def left_out(facet, value) = "#{facet.label} was left out: #{value.inspect.truncate(80)} is no #{NAMES.fetch(facet.type)}."

    def words(value) = { true => "yes", false => "no" }.fetch(value, value).to_s

    # Slashes stay, as in a DOI
    def address(facet, value) = facet.address&.sub("%s") { URI.encode_uri_component(value.to_s).gsub("%2F", "/") }
  end
end
