# frozen_string_literal: true

require_relative "query"

module Htmseek
  # A query as HTM is asked it. Which filter becomes what is written down here,
  # and only here:
  #
  #   facet.room.hall         metadata: { "room" => "hall" }; two values of a facet with a single value: either
  #   facet.keywords.shade    metadata: { "keywords" => "shade" }; two of a list: both, [ [ "shade", "damp" ] ]
  #   facet.source.3          metadata: { "source_ids" => 3 }
  #   term..beds:north        tags: every one of them, each with what is below it
  #   name.plant.fern         entities: every one of them, by its number
  #   like, only              metadata: { "document_id" => [ ... ] }, those that are in all of these lists
  #   the years               timeframe:, and only what is dated: HTM has a time for everything
  #
  # It asks nobody. What has to be looked up first is given, see ResultSet::Found.
  class Matching
    DOCUMENT = "document_id"

    # A facet as the address and HTM know it. HTM compares values with their type: 1998 is not "1998".
    Column = Data.define(:facet) do
      # @return [String] its key in HTM's metadata
      def name = source? ? "source_ids" : facet.key

      # @return [Boolean] whether a document has one value of it at most
      def single? = facet.type != :list

      # @param text [String] as in the address
      # @return [Object, nil] as it is stored; nil when it is no value of this facet, or not for HTM to compare
      def value(text)
        return if lists?
        return Integer(text, 10, exception: false) if source?

        single? ? Facet.stored(facet.cast(text)) : text
      end

      # @return [Boolean] whether it finds the documents of a value itself
      def lists? = !facet.ids.nil?

      # @param value [Object]
      # @param more [Array<Object>]
      # @return [Object] what HTM is asked for
      def wanted(value, *more)
        return value if more.empty?

        single? ? [ value, *more ] : [ [ value, *more ] ]
      end

      # @return [Boolean] whether it is that of the attached sources
      def source? = facet.key == Core::SOURCE.key
    end

    attr_reader :query

    # @param query [Query]
    # @param facets [Array<Facet>] those that are declared for the collection
    # @param found [Hash{Query::Filter => Object}] what was looked up: the documents of a "like" and of a facet that
    #   finds them itself, and the number or the text of a name. nil, or not there: nobody knows it
    # @param meaning [Hash] strategy:, sources: and min_similarity: when a model has to be asked
    def initialize(query, facets: [], found: {}, meaning: {})
      @query   = query
      @meaning = meaning
      @columns = facets.to_h { [ it.key, Column.new(it) ] }
      @senses  = query.filters.to_h { [ it, [ found[it], itself(it), column_of(it)&.value(it.value) ].compact.first ] }
    end

    # @return [Array(String, Hash)] the words, or nil, and the options of HTM#facets. HTM#recall takes them but for min_similarity:
    def to_a = [ query.words, { **options, **@meaning } ]

    # @return [Boolean] whether a model is asked
    def model? = @meaning.any?

    # @param meaning [Hash] as for new
    # @return [Matching] the same filters
    def by_meaning(**meaning) = dup.tap { it.instance_variable_set(:@meaning, meaning) }

    # @return [Array<Query::Filter>] those that mean nothing here
    def unknown = query.filters.select { sense(it).nil? }

    # @return [Boolean] whether nothing can match, so that nobody has to be asked
    def nothing? = unknown.any? || documents == []

    # @return [Array<Integer>, nil] the only documents it can be; nil: any
    def documents = lists.reduce(:&)

    # @param key [String] of a facet
    # @return [Column, nil]
    def column(key) = @columns[key]

    # Those with a filter that a second value would widen, so they are counted as if they had none
    #
    # @return [Array<Column>]
    def open_columns = valued.keys.select(&:single?)

    private

    def options
      years = query.years
      { distinct: DOCUMENT, metadata: metadata.merge(years ? { "dated" => true } : {}), timeframe: (span(years) if years), **terms, **names }.compact
    end

    def metadata
      wanted = valued.to_h { |column, filters| [ column.name, column.wanted(*filters.map { sense(it) }) ] }
      listed = documents
      listed ? { DOCUMENT => listed, **wanted } : wanted
    end

    def terms = asked(:tags, query.filters_of(:term))
    def names = asked(:entities, query.filters_of(:name))

    # @return [Hash] every one of them has to hold
    def asked(option, filters)
      return {} if filters.empty?

      { option => filters.map { sense(it) }, "#{option.to_s.sub(/ies\z/, "y").delete_suffix("s")}_match": :all }
    end

    # @return [Hash{Column => Array<Query::Filter>}] the facets that HTM compares itself
    def valued = query.filters_of(:facet).group_by { column_of(it) }.reject { |column, _| column.nil? || column.lists? }

    # @return [Array<Array<Integer>>] the documents of each filter that is a list of them
    def lists = query.filters.select { it.lists? || column_of(it)&.lists? }.filter_map { sense(it) }

    def column_of(filter) = (@columns[filter.key] if filter.kind == :facet)

    # @return [Object, nil] of a filter that needs no facet and no looking up. What cannot be a tag is known to nobody
    def itself(filter)
      case filter
      in { kind: :only } then filter.documents
      in { kind: :term, value: HTM::InputValidator::TAG_FORMAT => tag } then tag
      else nil
      end
    end

    # @return [Object, nil] what the filter stands for in HTM
    def sense(filter) = @senses[filter]

    # Ruby's own zone: a document's date is stored as midnight there. HTM wants both ends.
    def span(years) = Time.new(years.begin || 1)..Time.new(years.end || 9_999, 12, 31, 23, 59, 59)
  end
end
