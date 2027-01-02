# frozen_string_literal: true

require_relative "text"

module Htmseek
  module Crew
    # What the robots are told about the documents they work with: the words of
    # the collection's domain, put so that they fit into the instructions. A
    # sentence that needs a word the domain does not have is left out.
    class Words
      # A name that the pages narrow by, such as where a text appeared: what a chart counts by, and its title
      Venue = Data.define(:key, :title)

      # @param domain [Htmseek::Domain]
      # @param vocabularies [Array<Htmseek::Vocabulary>] those of the collection
      # @param facets [Array<Htmseek::Facet>] those of its documents
      # @param origin [Registry::Origin] what its sources say about their texts
      def initialize(domain, vocabularies: domain.vocabularies, facets: [], origin: Registry::Origin.new)
        @domain       = domain
        @wording      = domain.wording
        @briefing     = domain.briefing
        @vocabularies = vocabularies
        @facets       = facets
        @origin       = origin
      end

      # @param data [Htmseek::Dataset]
      # @return [Words] of its domain and the kinds of its sources
      def self.of(data)
        registry, kinds = Htmseek.registry, data.kinds
        new(data.domain, vocabularies: data.vocabularies, facets: registry.facets_for(kinds:), origin: registry.origin_of(kinds:))
      end

      attr_reader :domain, :briefing

      # @param more [Hash] what else the instructions have places for
      # @return [String] the instructions with the words in place
      def put(instructions, **more) = format(instructions, **fields, **more)

      # Every place there is in the instructions
      #
      # @return [Hash{Symbol => String}]
      def fields
        corpus, subject = @origin.corpus, @wording.subject
        { documents:, noun:, source_documents: [ corpus, corpus ? noun : documents ].compact.join(" "), text: with_article(text),
          reader: with_article(@wording.reader), on_subject: (" about #{subject}" if subject).to_s, topic: @briefing.topic, act: @briefing.act,
          kinds: sought.join(", "), leading: sought.first, listing: @briefing.listing&.then { " #{it}" }.to_s,
          beyond: (", not in all of #{corpus}" if corpus).to_s, beyond_all: (", not all of #{corpus}" if corpus).to_s }
      end

      # What is read, in the plural: "medical articles"
      def documents = @wording.documents
      # The same in one word: "articles"
      def noun = @wording.noun

      # Whether a question asks for a number of documents: "How many articles are about ...?", "the number of documents
      # from 2020". Only a count answers that. Not "How many patients ...?", which the texts answer, nor "How many
      # articles did the review include?", which asks for what one of them says.
      #
      # @param question [String]
      # @return [Boolean]
      def count_wanted?(question)
        own  = [ *documents.split, "different" ].map { Regexp.escape(it) }.join("|")
        many = [ noun, "documents" ].map { Regexp.escape(it) }.join("|")
        question.match?(/\b(?:how many|number of)\s+(?:of\s+)?(?:(?:the|these|those|all|its|your|#{own})\s+)*(?:#{many})\b(?!\s+(?:did|does)\b)/i)
      end

      # What the text of one is called: "abstract"
      def text = @origin.text

      # @return [String] what the texts are that an answer was written from: "library notes"
      def texts = [ @origin.corpus, "#{text}s" ].compact.join(" ")

      # @return [Hash{String => String}] type of each kind a question can ask for => what those are called
      def types = @domain.placed.to_h { [ it.type, it.asked ] }

      # @param type [String]
      # @return [String, nil] the colour of its place, as a name
      def color(type) = @domain.kind(type)&.place&.then { "token:c#{it}" }

      # @return [Array<String>] what a question may ask for all of
      def sought = [ @briefing.sought, @domain.kinds.map { |kind| kind.plural.downcase }, [ "names" ] ].find(&:any?)

      # @return [Hash{String => String}] what a question may name: one => many
      def named
        kinds = @domain.kinds.to_h { [ it.label.downcase, it.plural.downcase ] }
        [ @briefing.named, kinds, { "name" => "names" } ].find(&:any?)
      end

      # @return [String] "diseases, genes or drugs"
      def several_named = Words.either(named.values)
      # @return [String] "disease, gene or drug"
      def one_named = Words.either(named.keys)

      # @return [String, nil] what the kinds stand for besides: "chemical: drugs; ..."
      def stand_for = @briefing.types.map { |type, words| "#{type}: #{words}" }.join("; ").then { it unless it.empty? }

      # @return [String, nil] the same of the first, in a sentence
      def also_for = @briefing.types.first&.then { |type, words| "#{type} is also for #{words}" }

      # @return [Array(String, String)] two subjects as examples
      def subjects = @briefing.subjects

      # Words that name everything, and no subject
      #
      # @return [Array<String>] as from Text.words
      def everything
        own = [ *named.keys, *named.values, *sought, *@briefing.types.keys, *@origin.corpus, *terms&.item, *venue&.key ]
        words_in([ "all everything any topic entity year", *own.grep_v(/[_\s]/) ].join(" "))
      end

      # @param text [String, nil]
      # @return [Array<String>] those of its words that matter in the domain
      def words_in(text) = Text.words(text, briefing.ignored)

      # @return [Htmseek::Vocabulary, nil] whose terms are counted in a chart
      def terms = @vocabularies.first

      # @return [Hash{String => String}] what those are called in a request for a chart => in its title; empty without a vocabulary
      def counted_terms = terms.to_h.values_at(:title, :item).then { |title, item| item ? { "#{item}s" => "#{title} #{item}s" } : {} }

      # @return [Venue, nil] where the documents appeared, see Described#venue
      def venue = @facets.find { it.type == :text && it.narrow }&.then { "#{it.label}s" }&.then { Venue.new(key: it.downcase, title: it) }

      # @param words [Array<String>]
      # @return [String] "a, b or c"
      def self.either(words) = words.size < 2 ? words.join : "#{words[..-2].join(", ")} or #{words.last}"

      private

      def with_article(noun) = "#{noun.match?(/\A[aeiou]/i) ? "an" : "a"} #{noun}"
    end
  end
end
