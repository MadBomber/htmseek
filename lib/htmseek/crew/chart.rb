# frozen_string_literal: true

require_relative "mentions"
require_relative "timeline"
require_relative "vega"
require_relative "words"

module Htmseek
  module Crew
    # The charts the analyst can ask for. It names one of a few things to count
    # and what the articles are about; the numbers and the drawing come from here.
    #
    # by: the robot that drew it; title:, caption: in words; facts: the numbers as the writer reads them;
    # spec: Vega-Lite, with the article ids of each mark so that a click lights them up
    Chart = Data.define(:number, :by, :shows, :title, :caption, :facts, :spec, :article_ids) do
      # What can be counted => what the analyst is told about it. The terms of the
      # vocabulary and where the documents appeared only when the collection has any.
      #
      # @param words [Words]
      # @return [Hash{String => String}]
      def self.menu(words)
        noun, venue = words.noun, words.venue&.key
        { "articles_by_year" => "how many #{noun} appeared each year", "entities" => "which entities of one type are in the most #{noun}",
          **words.counted_terms.transform_values { "the most common #{it}" }, **(venue ? { venue => "which #{venue} published them" } : {}),
          "topics" => "which topics of the memory they belong to" }
      end

      # @param shows [String] a key of .menu
      # @param about [String, nil] what the articles are about; "a vs b" or "a, b" gives a line for each, by year only
      # @param type [String, nil] of the entities: a key of Words#types
      # @param query [String] what the memory was narrowed by to get the data; "" when it is all
      # @return [Chart, nil] nil when there is nothing to count
      # @raise [ArgumentError] for anything not on the menu
      def self.build(data, shows:, about: nil, type: nil, number: 1, by: "analyst", query: "")
        words = Words.of(data)
        must_be_one_of!(menu(words).keys, "chart", shows)
        must_be_one_of!(words.types.keys, "entity type", type) if type

        Charting.new(data, Order.new(about: subject(about, words), type:, number:, by:, query:)).draw(shows)
      end

      # @raise [ArgumentError] for the robot, which may choose again
      def self.must_be_one_of!(choices, kind, chosen)
        raise ArgumentError, "There is no #{kind} #{chosen.inspect}. Choose one of: #{choices.join(', ')}." unless choices.include?(chosen)
      end

      # "The most common diseases" are counted in all articles, not in those with the word "disease"
      def self.subject(about, words)
        about = about.to_s
        (words.words_in(about.tr("_", " ")) - words.everything).empty? ? "" : about.strip
      end
      private_class_method :subject

      # @return [Hash] for the page
      def card = to_h.except(:facts)

      # Whether another one shows the same
      def like?(other) = [ title, facts ] == [ other.title, other.facts ]
    end

    # Rows of a list that are drawn
    MOST_BARS = 12

    # A list of names by the number of their articles, which may be too long to show.
    # What is left out is said wherever the list is read.
    #
    # what: they are, in words; all: name:, articles:, ids: of each, the longest bar first
    Ranking = Data.define(:what, :all) do
      def rows = all.first(MOST_BARS)

      # @return [Hash] which: rows are shown; rest: a sentence about the others; note: for the caption
      def scope
        kind  = what.downcase
        count = all.size
        shown = rows.size
        return { which: "all #{kind}", rest: nil, note: nil } if count == shown

        { which: "the #{shown} of #{count} #{kind} that are in the most articles", note: "The #{shown} in the most articles, of #{count}.",
          rest: " The other #{count - shown} are in #{all[shown][:articles]} or fewer each and not shown." }
      end

      # @param where [String] "In the 3 articles about ..."
      # @return [String] as the writer reads it
      def facts(where)
        which, rest = scope.values_at(:which, :rest)
        "#{where}, #{which}, with the number of articles: #{rows.map { "#{it[:name]} (#{it[:articles]})" }.join(', ')}.#{rest}"
      end
    end

    # What Charting is asked for, see Chart.build
    Order = Data.define(:about, :type, :number, :by, :query) do
      def whole? = query.empty?
    end

    # Counts what is asked for. See Chart.build.
    class Charting
      def inspect = "#<#{self.class}>"

      def initialize(data, order)
        @data     = data
        @words    = Words.of(data)
        @order    = order
        @mentions = Mentions.new(data)
      end

      # @param shows [String] a key of Chart.menu
      # @return [Chart, nil]
      def draw(shows)
        case shows
        when "articles_by_year" then articles_by_year
        when "entities"         then entities
        when "topics"           then topics
        when @words.venue&.key  then venues
        else terms
        end
      end

      def articles_by_year
        compared = Comparison.of(about, @data.articles) { @mentions.articles(it) }
        chart(compared.article_ids, shows: "articles_by_year", title: compared.title, facts: compared.facts, spec: compared.spec) unless compared.empty?
      end

      def entities
        type = @order.type
        rows = @mentions.entities(about, type:).map { { name: it.name, type: it.entity.type.tr("_", " "), articles: it.count, ids: it.article_ids } }
        bars("entities", @words.types.fetch(type, "entities").capitalize, rows, @words.color(type) || "token:c2")
      end

      # The terms of the vocabulary that the documents are filed under
      def terms
        @words.counted_terms.map { |key, title| bars(key, title, tally { terms_of(it) }, "token:c3") }.first
      end

      # Where the documents appeared
      def venues = @words.venue.then { |venue| bars(venue.key, venue.title, tally { [ it.venue ] }) }
      def topics = bars("topics", "Topics", tally { [ topic_of(it) ] })

      private

      def about = @order.about
      def found = @found ||= @mentions.articles(about)
      def scope = about.empty? ? (@order.whole? ? "in the memory" : "asked about") : "about #{about}"

      # @yieldparam article [Dataset::Article]
      # @yieldreturn [Array<String, nil>] the names it counts for
      # @return [Array<Hash>] name:, articles:, ids: of each name, the most articles first
      def tally
        groups = Hash.new { |hash, key| hash[key] = [] }
        found.each { |article| yield(article).compact.each { groups[it] |= [ article.id ] } }
        groups.map { |name, ids| { name:, articles: ids.size, ids: } }.sort_by { [ -it[:articles], it[:name] ] }
      end

      def topic_of(article) = @data.topic(article.topic)&.name&.split(", ")&.first

      # @return [Array<String>] its terms of the vocabulary, without the subject itself
      def terms_of(article)
        subject, name = @words.words_in(about), @words.terms.name
        article.tag_ids.filter_map { @data.tag(it) }.select { it.vocabulary == name }.map(&:label).reject { @words.words_in(it) == subject }.uniq
      end

      def bars(shows, what, all, color = Vega::BLUE)
        return if all.empty?

        ranking = Ranking.new(what:, all:)
        chart(found.map(&:id), shows:, title: "#{what} in articles #{scope}", facts: ranking.facts("In the #{Text.plural(found.size, 'article')} #{scope}"),
              spec: Vega.bars(ranking.rows, color), note: ranking.scope[:note])
      end

      # @param note [String, nil] in front of the caption
      # @param drawn [Hash] shows:, title:, facts:, spec:
      def chart(article_ids, note: nil, **drawn)
        basis = "Counted in #{@order.whole? ? "this memory" : "what was asked about"}: #{article_ids.size} of its #{@data.articles.size} articles#{", by title, #{@words.text}, entities and tags" unless about.empty?}."
        Chart.new(number: @order.number, by: @order.by, article_ids:, caption: [ note, basis ].compact.join(" "), **drawn)
      end
    end
  end
end
