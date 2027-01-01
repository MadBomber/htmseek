# frozen_string_literal: true

module Htmseek
  class ResultSet
    # What is close to the words in meaning. Only this asks a model: the one that makes
    # a vector of the words.
    class Meaning
      NEAR = 40 # documents that are looked at
      MOST = 10 # that are shown

      # What HTM is asked with m=1: what has the words, or is close to them, or has a name that they name. Without
      # sources: a model would read the words for tags too, which takes seconds.
      #
      # @param query [Query]
      # @param settings [Hash] of the core
      # @return [Hash] options of HTM#facets
      def self.options(query, settings)
        query.meaning && query.words? ? { strategy: :hybrid, sources: %i[fulltext vector entities], min_similarity: from(settings) } : {}
      end

      # @return [Float]
      def self.from(settings) = settings["meaning_from"] / 100.0

      # @param set [ResultSet]
      # @param place [Place]
      # @param asking [Asking]
      def initialize(set, place, asking)
        @set    = set
        @place  = place
        @asking = asking
      end

      # @return [Array<Hit>] what passes all filters and is close, but is not in the set; the closest first
      def hits
        return [] unless wanted?

        near = matching.nothing? ? [] : @asking.facets(matching, by: {}, ids: true)[:ids].first(NEAR)
        near.empty? ? [] : Hits.new(@set, @place, @asking, ids: (near - @asking.among(@set.asked, near)).first(MOST), matching:).to_a
      end

      # The same search with these taken in, to say how many it finds before anybody wants it. No model is asked for
      # that: #hits has asked for the vector of the words. HTM keeps what it finds, so the search itself has it then
      #
      # @return [ResultSet, nil] nil where nothing is offered, or a model would have to be asked
      def taken_in = (@set.narrowed { it.by_meaning(true) } if wanted? && Memory::QuestionVectors.known?(@set.query.words))

      private

      def wanted? = @set.query.then { it.words? && !it.meaning } && @place.settings["search_by_meaning"]

      def matching = @matching ||= @set.asked.by_meaning(strategy: :vector, min_similarity: self.class.from(@place.settings))
    end
  end
end
