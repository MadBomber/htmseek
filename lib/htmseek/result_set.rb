# frozen_string_literal: true

require_relative "matching"
require_relative "per_collection"

module Htmseek
  # The documents that match a query in a collection: how many there are, which, and
  # how they spread over the facets. Every view shows what is in here and nothing else.
  #
  # It asks HTM when it is asked, and each thing once. No model is needed, unless
  # the query says so. All of it happens in the collection's namespace.
  #
  #   set = Htmseek::ResultSet.new(Htmseek::Query.read("q=shade&f=facet.room.hall"), collection)
  #   set.total                                       # => 57
  #   set.facets(by: { time: :month })                # any other count over the same documents
  #   set.narrowed { it.in_years(2001..2004) }.total  # => 45
  class ResultSet
    KEPT = 1_000 # HTM lists no more ids than this

    # A model does not answer
    SILENT = [ HTM::EmbeddingError, HTM::CircuitBreakerOpenError ].freeze

    %w[place asking likeness found counts suggestions called hits meaning trouble answer].each { require_relative "result_set/#{it}" }

    attr_reader :query

    # @param query [Query]
    # @param collection [::Collection]
    # @param registry [Registry]
    # @param memory [#call] yields the HTM to ask; a test seam
    # @param place [Place] what is known about the collection already
    def initialize(query, collection, registry: Htmseek.registry, memory: nil, place: Place.new(collection, registry))
      @query  = query
      @place  = place
      @memory = memory
      @asked = nil
      @asking = Asking.new(place, memory:)
    end

    def collection = @place.collection

    # Once the model did not answer it is not asked again: the sets are then those of the words alone, also the
    # ones narrowed from this one, which share its place. So a request asks a model that is down once
    #
    # @return [String, nil] what is wrong, nil before it was asked
    def trouble = @place.troubles.first

    # @return [Integer] of the collection, read once: what is said here is about that one
    def revision = @place.revision

    # @return [Integer]
    def total = first[:total]

    # @return [Boolean] false: there are more than total
    def exact? = first[:total_is] == :exact && !found.capped?

    # @return [Array<Integer>] the first KEPT documents in the query's order
    def ids = @ids ||= @place.within { Order.new(query, found).of(first[:ids], all: complete?) }

    # @return [Boolean] whether ids are all of them
    def complete? = exact? && total <= KEPT

    # @param limit [Integer]
    # @return [Boolean] whether these are all of them, and no more than limit
    def at_most?(limit) = complete? && total <= limit

    # @return [Symbol, nil] the order that ids are in: :best, :newest or :oldest. nil: HTM listed as many as it does and
    #   took documents without a date for new ones, so these are the newest of nothing
    def sort
      wanted = Order.ranked?(query) ? :best : :newest
      return query.sort || wanted if complete?

      wanted if wanted == :best || counts.years.undated.zero?
    end

    # @return [Counts]
    def counts = @counts ||= Counts.new(self, @place)

    # @return [Array<Suggestion>] filters that would narrow it well; none while it is small enough to be drawn
    def suggestions
      return [] unless total > @place.settings["graph_limit"]

      Suggestions.new(Suggestions::Counted.new(facets: narrowing(counts.facets), terms: counts.terms, names: counts.names), total).to_a
    end

    # A second value of a facet with a single value widens the search. So the others of such a facet are counted
    # as if none was chosen, which is not what a click on one of them gives
    #
    # @param groups [Array<Counts::Group>]
    # @return [Array<Counts::Group>] those where choosing a value narrows
    def narrowing(groups)
      open = asked.open_columns.map { "facet.#{it.facet.key}" }
      groups.reject { open.include?(it.of) }
    end

    # @return [Array<Query::Filter>] those that mean nothing in this collection
    def unknown = asked.unknown

    # @return [Array<Hit>] the page
    def hits = @hits ||= attempt { Hits.new(self, @place, @asking).to_a }

    # Asks a model, which takes a while
    #
    # @return [Array<Hit>] what is close to the words in meaning, but not in the set
    def close
      @close ||= @place.within { Meaning.new(self, @place, @asking).hits }
    rescue *SILENT => e
      troubled(e)
      @close = []
    end

    # @return [Array<Suggestion>] what has the words for its name, see Called
    def called = Called.new(self, @place).to_a

    # @return [ResultSet, nil] this one with what is close taken in, see Meaning#taken_in
    def taken_in = Meaning.new(self, @place, @asking).taken_in

    # @return [Array<Integer>] the documents of the page
    def page_ids = ids.drop((query.page - 1) * size).first(size)

    # @return [Integer] documents on a page
    def size = @place.settings["results_shown"]

    # @return [Integer]
    def pages = ids.size.ceildiv(size)

    # Counts of anything else over this set
    #
    # @param by [Hash] as for HTM#facets, and except: too
    # @return [Hash] as HTM#facets gives it, of documents
    def facets(by:, except: []) = attempt { @place.within { @asking.facets(asked, by:, except:) } }

    # Which of some documents are in the set. They are no filter of the query, which could take no more of them
    #
    # @param ids [Array<Integer>] no more than KEPT
    # @return [Array<Integer>]
    def among(ids) = attempt { @place.within { @asking.among(asked, ids) } }

    # The set of another query of this collection, such as the same one in other years
    #
    # @yieldparam query [Query]
    # @yieldreturn [Query]
    # @return [ResultSet]
    def narrowed = self.class.new(yield(query), collection, memory: @memory, place: @place)

    # @return [ResultSet] all documents of the collection
    def whole = query.empty? ? self : narrowed { Query.new }

    # What HTM is asked, for whoever calls HTM#recall themselves
    #
    # @return [Array(String, Hash)] the words, or nil, and the options
    def matching = asked.to_a

    # For what HTM is asked outside of here: when the model does not answer, the block is run again, and
    # #matching is then that of the words alone
    def attempting(&) = attempt(&)

    # What reads a Dataset, of these documents only
    #
    # @param limit [Integer] the first so many of ids
    # @return [Dataset]
    def dataset(limit: KEPT) = Dataset.part(collection, ids.first(limit), revision:)

    # @return [Matching]
    def asked
      @asked = nil if trouble && @asked&.model? # another of these sets has found the model silent
      @asked ||= Matching.new(query, facets: [ *@place.facets, Core::LACKS ], found: @place.within { found.to_h }, meaning: trouble ? {} : Meaning.options(query, @place.settings))
    end

    # @return [Hash] what HTM says to the first question, which is for most of what is shown
    def first
      @first ||= attempt { @place.within { @asking.facets(asked, by: Counts.first_question(self, @place), except: %i[time], ids: true) } }
    end

    # @return [Array] another one whenever an answer about this set would be
    def digest = [ *@place.digest, query.fingerprint, query.page ]

    # @return [Array] the same for every page of it: another one whenever its documents would be
    def fingerprint = [ @place.digest, query.fingerprint ]

    private

    # When the model does not answer, the words alone have to do
    def attempt
      yield
    rescue *SILENT => e
      raise unless asked.model?

      troubled(e)
      @asked = @first = @ids = nil
      yield
    end

    def troubled(error) = @place.troubles.replace([ Trouble.words(error) ])

    def found = @found ||= Found.new(query, @place)
  end
end
