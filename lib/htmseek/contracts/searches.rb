# frozen_string_literal: true

module Htmseek
  module Contracts
    # A search that is made up, for the tests of what a plugin does with its +search+: no database, no model,
    # and nothing of the core to name but this.
    #
    #   search = Htmseek::Contracts::Searches.of([ 1, 2, 3 ], "f=facet.room.hall", values: { "room" => { "hall" => 3 } })
    #   search.total                 # => 3
    #   search.count("room").values  # => { "hall" => 3 }
    #   search.chosen("room")        # => [#<Choice value="hall" filter="facet.room.hall">]
    #
    # It is a Htmseek::Search, so what it makes of the answers is what a controller's search makes of HTM's.
    # It has no documents: what reads a Htmseek::Library is tested with a collection.
    module Searches
      # What a made-up search is asked for and has no answer to
      class MadeUp < StandardError; end

      # The documents that match, as far as a Htmseek::Search looks at them
      Set = Data.define(:ids, :query, :complete, :exact, :values, :capped, :left, :inside, :asked, :trouble) do
        def complete?   = complete
        def exact?      = exact
        def total       = ids.size
        def suggestions = []

        def facets(by:, **)
          return left_over if by.empty?

          facet = by.fetch(:metadata).keys.first
          return among if facet == Matching::DOCUMENT

          { metadata: { facet => values.fetch(facet, {}) }, total_is: (capped ? :capped : :exact), capped: [] }
        end

        def narrowed = with(query: yield(query))

        %i[collection revision fingerprint].each do |name|
          define_method(name) { raise MadeUp, "A made-up search has no documents and keeps nothing: test what needs them with a collection." }
        end

        private

        def left_over
          asked << :total
          { total: left.fetch(query.filters.last.value) }
        end

        def among
          asked << :documents
          { metadata: { Matching::DOCUMENT => (query.filters_of(:only).last.documents & inside).to_h { [ it.to_s, 1 ] } } }
        end
      end

      module_function

      # @param ids [Array<Integer>] the documents that it lists; total is their number
      # @param query [String] as an address has it: "q=shade&f=facet.room.hall"
      # @param complete [Boolean] whether ids are all that match
      # @param exact [Boolean] whether total is exact
      # @param values [Hash{String => Hash{String => Integer}}] key of a facet => what count(facet) says
      # @param capped [Boolean] whether those are minimums
      # @param left [Hash{String => Integer}] value => what total_with(facet, value) says
      # @param inside [Array<Integer>] the documents that match beyond ids: among(...) gives those of these that it is asked about
      # @param asked [Array<Symbol>] filled with what was asked beside the values: :total for a total_with, :documents for an among
      # @param trouble [String, nil] what search.trouble says
      # @return [Htmseek::Search]
      def of(ids, query = "", complete: true, exact: true, values: {}, capped: false, left: {}, inside: [], asked: [], trouble: nil)
        Search.new(Set.new(ids:, query: Query.read(query), complete:, exact:, values:, capped:, left:, inside:, asked:, trouble:))
      end

      # What is above HTM's limit is tried with a smaller one: a test does not need more than 1,000 documents.
      # Not for tests that run beside each other in one process
      #
      # @param limit [Integer] what Htmseek::Search.limit says within the block
      # @yield
      # @return [Object] the block's
      def with_limit(limit)
        real = ResultSet::KEPT
        limited(limit)
        yield
      ensure
        limited(real)
      end

      def limited(limit)
        ResultSet.send(:remove_const, :KEPT)
        ResultSet.const_set(:KEPT, limit)
      end
    end
  end
end
