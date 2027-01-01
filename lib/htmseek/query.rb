# frozen_string_literal: true

require "uri"
require_relative "plugin_api"

module Htmseek
  # What is searched for, as it stands in the address: words, filters and years.
  # It knows nothing of a collection or of HTM. public/js/query.js is its twin in
  # the browser; test/fixtures/queries.json holds them together.
  #
  # words   - String, or nil
  # filters - [Filter], in the order they were added: every one narrows
  # years   - a Range of Integers, open at one end or none; nil: all
  # meaning - whether what is only close in meaning belongs to it
  # sort    - :newest or :oldest; nil: best match first, or newest without words
  class Query < Value.define(words: nil, filters: [], years: nil, meaning: false, sort: nil, page: 1)
    # Something in the address cannot be read. The message is a sentence for the page
    class Malformed < StandardError; end

    MOST_FILTERS = 20

    # @param string [String] the part of the address after the question mark
    # @return [Query]
    # @raise [Malformed]
    def self.read(string) = Reading.new(string).query

    # @param filters [Array<Filter>]
    # @return [Array<Filter>] each once
    # @raise [Malformed]
    def self.together(filters)
      filters = filters.uniq
      raise Malformed, "A search can have at most #{MOST_FILTERS} filters." if filters.size > MOST_FILTERS
      raise Malformed, "A search can be like one document only." if filters.count(&:like?) > 1

      filters
    end

    # @return [String] as it stands in the address; "" for the empty one
    def to_s = [ *in_order(filters.map(&:to_s)), *("p=#{page}" if page > 1) ].join("&")

    # @return [String] the same for every way to write the same search, whatever the page
    def fingerprint = in_order(filters.map(&:to_s).sort_by { URI.encode_www_form_component(it) }).join("&")

    # @param other [Object]
    # @return [Boolean] whether it is the same page of the same search
    def ==(other) = other.is_a?(Query) && identity == other.identity
    alias eql? ==

    def hash = identity.hash

    # @param filter [Filter] a document it shall be like takes the place of the one before
    # @return [Query] this one when it has the filter already
    def with(filter)
      return self if has?(filter)

      others = filter.like? ? filters.reject(&:like?) : filters
      changed(filters: Query.together([ *others, filter ]))
    end

    # @param filter [Filter]
    # @return [Query] this one when it does not have the filter
    def without(filter) = has?(filter) ? changed(filters: filters - [ filter ]) : self

    # @param filter [Filter]
    # @return [Query]
    def toggle(filter) = has?(filter) ? without(filter) : with(filter)

    # @param filter [Filter]
    # @return [Boolean]
    def has?(filter) = filters.include?(filter)

    # @param range [Range<Integer>, nil]
    # @return [Query]
    def in_years(range) = changed(years: range)

    # @param on [Boolean]
    # @return [Query]
    def by_meaning(on) = changed(meaning: on)

    # @param number [Integer]
    # @return [Query]
    def on_page(number) = changed(page: number)

    # @param kind [Symbol]
    # @param key [String, nil] nil: any
    # @return [Array<Filter>]
    def filters_of(kind, key = nil) = filters.select { it.kind == kind && [ nil, it.key ].include?(key) }

    # @return [Boolean]
    def words? = !words.nil?

    # @return [Boolean] whether nothing narrows
    def empty? = !words? && filters.empty? && years.nil?

    protected

    def identity = [ fingerprint, page ]

    private

    # Every change goes back to the first page, unless it is the page that changes
    def changed(**changes) = self.class.new(**to_h, page: 1, **changes)

    # @param filters [Array<String>]
    # @return [Array<String>] "name=value" of all but the page, as every address has them
    def in_order(filters)
      given = { "q" => words, "f" => filters, "y" => Reading.written(years), "m" => ("1" if meaning), "s" => sort }
      given.flat_map { |name, values| Array(values).map { "#{name}=#{URI.encode_www_form_component(it)}" } }
    end
  end
end

require_relative "query/filter"
require_relative "query/reading"
