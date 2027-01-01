# frozen_string_literal: true

require_relative "query"

module Htmseek
  # A query as HTM is asked it. Which filter becomes what is written down here,
  # and only here:
  #
  #   facet.room.hall         metadata: { "room" => "hall" }; two values of a facet with a single value: either
  #   facet.lacks.room        metadata: { "room" => [ Memory::Lacking.of("room") ] }, one more value of a facet with a single value: with hall, either;
  #                           of a list, and of "date", metadata: { "lacks" => "keywords" }: with shade, nothing
  #   facet.keywords.shade    metadata: { "keywords" => "shade" }; two of a list: both, [ [ "shade", "damp" ] ]
  #   facet.source.3          metadata: { "source_ids" => 3 }
  #   facet.authors.Ann Lee   metadata: { "authors" => [ "Ann Lee", "A Lee" ] } when the facet says what a value means: any of them;
  #                           two such values of a list: one of each, [ [ "Ann Lee", "Bo" ], [ "A Lee", "Bo" ] ]
  #   term..beds:north        tags: every one of them, each with what is below it
  #   name.plant.fern         entities: every one of them, by its number
  #   like, only              metadata: { "document_id" => [ ... ] }, those that are in all of these lists
  #   the years               timeframe:, and only what is dated: HTM has a time for everything
  #
  # It asks nobody. What has to be looked up first is given, see ResultSet::Found.
  class Matching
    DOCUMENT = "document_id"

    # The stored values that one value of a facet stands for, see Facet#means. Any of them will do
    Stored = Data.define(:values)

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

      # @return [Boolean] whether "none" is one more value to HTM: two values of a list have to be there both, and
      #   documents that a facet found cannot be put together with others
      def takes_none? = single? && (!lists? || !facet.means.nil?)

      # @param value [Object] as it is stored, or Stored
      # @param more [Array<Object>]
      # @return [Object] what HTM is asked for. To HTM a list is any of its values, and a list in it is a stored list
      #   that holds all of those
      def wanted(value, *more)
        all = [ value, *more ]
        return any_of(all.map { it.is_a?(Stored) ? it.values : [ it ] }) if all.any?(Stored)
        return value if more.empty?

        single? ? all : [ all ]
      end

      # @param groups [Array<Array<Object>>] the stored values of each chosen one
      # @return [Array] any of them for a single value or one choice; else one of each group together
      def any_of(groups) = single? || groups.one? ? groups.flatten(1) : groups.first.product(*groups.drop(1))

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
      @senses  = query.filters.to_h { [ it, [ found[it], itself(it), none(it), column_of(it)&.value(it.value) ].compact.first ] }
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
    def valued = query.filters_of(:facet).select { compared?(it) }.group_by { column_of(it) }

    # @return [Array<Array<Integer>>] the documents of each filter that is a list of them
    def lists = query.filters.select { it.lists? || (column_of(it)&.lists? && !compared?(it)) }.filter_map { sense(it) }

    # @return [Boolean] whether HTM compares the value of this filter of a facet: not where the facet found documents
    def compared?(filter) = column_of(filter).then { |column| !column.nil? && (!column.lists? || sense(filter).is_a?(Stored)) }

    # @return [Column, nil] that of a facet; for "none" the one it is a value of
    def column_of(filter) = (lacked(filter) || @columns[filter.key] if filter.kind == :facet)

    # @return [Column, nil] the one that "none" is a value of, when the filter is that
    def lacked(filter)
      return unless filter.kind == :facet && filter.key == Core::LACKS.key && @columns.key?(filter.key)

      @columns[filter.value]&.then { it if it.takes_none? }
    end

    # @return [Stored, nil] what "none" stands for beside the other values of its facet
    def none(filter) = lacked(filter)&.then { Stored.new(values: [ Memory::Lacking.of(it.name) ]) }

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
