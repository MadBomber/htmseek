# frozen_string_literal: true

require_relative "text"

module Htmseek
  module Crew
    # One memory the crew may cite
    #
    # Characters of an article that a robot reads: any abstract whole, and of a book the part that matters
    READ_AT_ONCE = 8_000

    # kind: article or proposition; status: how HTM knows it (HTM::Epistemics); text: all of it;
    # whole: the text of the article it is from, which is what a claim is held against:
    # a model took the single facts, and may have left out what matters;
    # passages: of an article in several pieces, those that were found, the best first;
    # briefing: of the domain
    #
    # An article is one memory here, however many pieces its text is in: it goes by the first of them.
    Evidence = Data.define(:id, :kind, :status, :text, :article_id, :title, :year, :venue, :url, :whole, :passages, :briefing) do
      def initialize(**given)
        super(article_id: nil, title: nil, year: nil, venue: nil, url: nil, whole: given[:text], passages: [], briefing: Briefing.new, **given)
      end

      # @param node_id [Integer] an article's or a proposition's
      # @param data [Dataset]
      # @param found [String, nil] the text of that memory, when it was searched for
      # @return [Evidence, nil] nil for a memory that is neither
      def self.of(node_id, data, status: nil, found: nil)
        article = data.article_of(node_id) or return
        fact    = data.proposition(node_id)
        source  = { **source_of(article), briefing: data.domain.briefing }
        said    = fact ? { id: node_id, kind: "proposition", status: "extracted", text: fact.text } : { **article_said(article, found), text: source[:whole] }
        new(**said, **{ status: }.compact, **source)
      end

      # @return [Hash] what is known of an article's memory
      def self.article_said(article, found) = { id: article.node_id, kind: "article", status: "asserted", passages: article.node_ids.size > 1 ? [ *found ] : [] }

      # @param article [Dataset::Article]
      # @return [Hash] what its memories have from it
      def self.source_of(article)
        title = article.title
        { whole: "#{title.delete_suffix('.')}. #{article.abstract}", article_id: article.id, title:, year: article.year, venue: article.venue, url: article.url }
      end

      # Memories of one article are one source
      def source_id = article_id || id

      # The article as a robot reads it when it needs more than a sentence
      #
      # @param wanted [String] the claim that is held against it, or the question
      # @return [String] all of it when it is not too long, else its title and the part that is nearest
      def reading(wanted)
        return whole if whole.size <= READ_AT_ONCE

        near = kind == "article" ? wanted : "#{text} #{wanted}"
        "#{title}\n#{Text.around(body, near, READ_AT_ONCE, **briefing.reading)}"
      end

      # @param claim [String]
      # @return [String] all that a number in the claim can be from
      def all_said(claim) = "#{title} #{year} #{text if kind == "proposition"} #{reading(claim)}"

      # The same article found again, by another of its pieces
      #
      # @param other [Evidence]
      # @return [Evidence]
      def with_passages_of(other) = with(passages: passages | other.passages)

      # What this memory says about something: an article's title and closest sentences, anything else whole
      #
      # @param count [Integer] how many sentences; with more than one the article's last as well, where the conclusion is
      def excerpt(wanted, count = 2)
        return text unless kind == "article"

        chosen = closest(wanted, count)
        ending = conclusion if count > 1
        chosen << ending if ending && !chosen.include?(ending)
        [ title.sub(/(?<![.?!])\z/, "."), *chosen ].join(" ")
      end

      # @return [String, nil] the last sentence that is about the study
      def conclusion = Text.sentences(body).reverse.find { !it.match?(briefing.closing) }

      # The one sentence a claim rests on. A title only when the abstract has nothing of it.
      def sentence(wanted)
        return text unless kind == "article"

        best = closest(wanted, 1).first
        best && shared(best, wanted) >= shared(title, wanted) / 2 ? best : title
      end

      # @param quote [String] words of this memory, see Text.plain
      # @return [String] the sentences that have them, or what it says itself
      def sentence_with(quote)
        return text unless kind == "article"

        start = quote.split.first(6).join(" ")
        found = [ *Text.sentences(body), title ].find { Text.plain(it).include?(start) }
        Text.shorten(found || sentence(quote), 600)
      end

      # @param claim [String] what cites this memory
      # @param quote [String, nil] the words of it that were found to say so
      # @return [String] what is shown with the citation
      def passage(claim, quote) = quote ? sentence_with(quote) : Text.shorten(sentence(claim), 600)

      # @return [String] one line of a robot's prompt
      def line(wanted, count = 2, max: 700)
        source = [ year, venue && Text.shorten(venue, 40) ].compact.join(", ")
        "[#{id}] (#{source}) #{Text.shorten(excerpt(wanted, count), max)}"
      end

      # @param wanted [String] the claim that cites it, or the question
      # @return [Hash] for the page
      def card(wanted) = to_h.except(:text, :whole, :passages, :briefing).merge(sentence: passage(wanted, nil))

      private

      def shared(said, wanted) = Text.shared(said, wanted, briefing.ignored)

      # @return [String] the article without its title
      def body = whole.delete_prefix(title.to_s.delete_suffix(".")).sub(/\A[.\s]+/, "")

      # @return [Array<String>] the sentences of the passages that were found, or of the article
      def closest(wanted, count) = Text.closest(passages.any? ? passages.join(" ") : body, wanted, count, **briefing.reading)
    end

    # The memories found in one run, the best first. The librarians work at
    # the same time, so it is locked.
    class Pool
      # As in reciprocal rank fusion; lower than HTM's 60, since these lists are short
      K = 10

      def initialize
        @items  = {}
        @scores = Hash.new(0.0)
        @lock   = Mutex.new
      end

      # Adds one ranked list
      #
      # @param found [Array<Evidence>] the best first
      # @return [Array<Evidence>] those not found before
      def add(found, weight: 1.0)
        @lock.synchronize do
          found.each_with_index { |item, rank| @scores[item.id] += weight / (K + rank) }
          fresh = found.map(&:id).uniq - @items.keys
          @items.merge!(found.group_by(&:id).transform_values { it.reduce(:with_passages_of) }) { |_id, known, again| known.with_passages_of(again) }
          @items.values_at(*fresh)
        end
      end

      # Moves memories to the front, in this order
      #
      # @param ids [Array<Integer>]
      # @return [Array<Integer>] those there are
      def favor(ids)
        @lock.synchronize { ids.uniq.select { @items.key?(it) }.each_with_index { |id, rank| @scores[id] += 1.0 / (rank + 1) } }
      end

      def [](id) = @lock.synchronize { @items[id] }
      def size   = @lock.synchronize { @items.size }
      def empty? = size.zero?

      # @param count [Integer] at most this many
      # @param each [Integer] at most this many of one article, so that one abstract does not fill the desk
      # @return [Array<Evidence>] the best first
      def best(count = nil, each: nil)
        ranked = ranking
        seen   = Hash.new(0)
        ranked = ranked.select { (seen[it.article_id] += 1) <= each } if each
        count ? ranked.first(count) : ranked
      end

      private

      def ranking = @lock.synchronize { @items.sort_by { |id, _| [ -@scores[id], id ] }.map(&:last) }
    end
  end
end
