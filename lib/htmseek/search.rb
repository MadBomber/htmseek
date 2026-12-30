# frozen_string_literal: true

module Htmseek
  # What a plugin may ask about the documents that match the query in the address. Its controller has one
  # as +search+ (Htmseek::PluginController); all of it is about the collection in the address and nothing else.
  #
  #   search.total                          # => 57
  #   search.ids                            # => [12, 7, ...] the first Search.limit of them, in the query's order
  #   search.count("authors").values        # => { "Ann Lee" => 4, "A Lee" => 1 }
  #   search.among([7, 8, 9])               # => #<Set: {7}>
  #   search.documents.cards(search.ids)    # their dates, titles and people
  #
  # What it is made of (ResultSet, Query) is the core's own, and may change.
  class Search
    # One value of a facet that the search is narrowed by. filter: as the address has it
    Choice = Data.define(:value, :filter)

    # The stored values of a facet among the documents, and how many documents have each.
    # capped: whether these are minimums, as there are more values or more documents than HTM counts
    Counted = Data.define(:values, :capped)

    # @return [Integer] HTM lists no more ids than this, and counts no more values of a facet
    def self.limit = ResultSet::KEPT

    # @param set [ResultSet]
    # @param plugin [String, nil] the name of the plugin whose controller asks: what is kept is kept for it
    def initialize(set, plugin: nil)
      @set       = set
      @plugin    = plugin
      @documents = nil
    end

    # @return [Hash] what every answer about a search begins with: query: as every address has it, and total:
    def about = { query: @set.query.to_s, total: total }

    # @return [Integer] how many documents match
    def total = @set.total

    # @return [Boolean] false: there are more than total
    def exact? = @set.exact?

    # @return [Array<Integer>] the first Search.limit documents, in the query's order
    def ids = @set.ids

    # @return [Boolean] whether ids are all of them
    def complete? = @set.complete?

    # @return [Boolean] whether nothing narrows it: these are all documents of the collection
    def everything? = @set.query.empty?

    # @return [Boolean] whether it is by meaning, so that every further question about it asks a model again
    def by_meaning? = @set.query.then { it.meaning && it.words? }

    # @return [String, nil] what went wrong with a model, in words for the page; then the words alone were looked for
    def trouble = @set.trouble

    # @return [Array<Hash>] filters that would narrow it well, as the results have them; none while it is small
    def suggestions = @set.suggestions.map(&:to_h)

    # @return [Integer] how many values a list beside the results shows, as the installation has set it
    def column_values = Settings.section("core")["column_values"]

    # @param facet [String] its key
    # @return [Array<Choice>] the values of it that the search is narrowed by already
    def chosen(facet) = @set.query.filters_of(:facet, facet).map { Choice.new(value: it.value, filter: it.to_s) }

    # @param facet [String] its key
    # @param value [String]
    # @return [String, nil] the filter that chooses the value, for context.narrow in the browser; nil when no address can say it
    def filter(facet, value) = facet_filter(facet, value)&.to_s

    # @param facet [String] the key of a facet whose values are stored
    # @return [Counted] of at most Search.limit values
    def count(facet)
      answer = @set.facets(by: { metadata: { facet => { limit: Search.limit } } })
      Counted.new(values: answer[:metadata].fetch(facet).transform_keys(&:to_s), capped: answer[:total_is] == :capped || answer[:capped].to_a.any?)
    end

    # @param facet [String] its key
    # @param value [String]
    # @return [Integer] how many documents are left after choosing the value; 0 when no address can say it
    # @raise [Query::Malformed] it would be one filter too many; a plugin's controller answers 400 with the sentence
    def total_with(facet, value)
      filter = facet_filter(facet, value)
      filter ? @set.narrowed { it.with(filter) }.facets(by: {})[:total] : 0
    end

    # @param ids [Array<Integer>] documents, any number
    # @return [Set<Integer>] those of them that match
    # @raise [Query::Malformed] see #total_with
    def among(ids) = ids.each_slice(Search.limit).flat_map { listed(it) }.to_set

    # @return [Library] the documents of the collection, to read what they say
    def documents = @documents ||= Library.new(@set.collection, revision: @set.revision, plugin: @plugin)

    # What is worked out of this search, whatever its page: kept for the last few searches until the collection
    # changes, for the plugin of the controller. Not kept when a model did not answer, before the block or
    # while it asked the search again: the documents are other ones then
    #
    # @param name [Symbol] of what it is
    # @yieldreturn [Object]
    # @return [Object]
    def keep(name)
      kept = documents.keep([ :searches, name ]) { Dataset::Parts.new }
      ids # the model is asked now, if at all
      return yield if trouble

      catch(:not_kept) { kept.fetch(@set.fingerprint) { yield.tap { throw :not_kept, it if trouble } } }
    end

    private

    # @return [Query::Filter, nil]
    def facet_filter(facet, value)
      filter = Query::Filter.new(kind: :facet, key: facet, value:)
      filter if filter.readable?
    end

    # One question for as many as HTM lists ids
    def listed(ids)
      only   = Query::Filter.new(kind: :only, key: "", value: ids.join("-"))
      answer = @set.narrowed { it.with(only) }.facets(by: { metadata: { Matching::DOCUMENT => { limit: Search.limit } } })
      answer[:metadata].fetch(Matching::DOCUMENT).keys.map { Integer(it.to_s, 10) }
    end
  end
end
