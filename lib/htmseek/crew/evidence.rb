# frozen_string_literal: true

require_relative "text"

module Htmseek
  module Crew
    # One memory the crew may cite
    #
    # kind: article or proposition; status: how HTM knows it (HTM::Epistemics); text: all of it;
    # whole: the text of the article it is from, which is what a claim is held against:
    # a model took the single facts, and may have left out what matters
    Evidence = Data.define(:id, :kind, :status, :text, :article_id, :title, :year, :journal, :pmid, :whole) do
      def initialize(**given) = super(article_id: nil, title: nil, year: nil, journal: nil, pmid: nil, whole: given[:text], **given)

      # @param node_id [Integer] an article's or a proposition's
      # @param data [Dataset]
      # @return [Evidence, nil] nil for a memory that is neither
      def self.of(node_id, data, status: nil)
        article = data.article_of(node_id) or return
        fact    = data.proposition(node_id)
        source  = source_of(article)
        said    = fact ? { kind: "proposition", status: "extracted", text: fact.text } : { kind: "article", status: "asserted", text: source[:whole] }
        new(id: node_id, **said, **{ status: }.compact, **source)
      end

      # @param article [Dataset::Article]
      # @return [Hash] what its memories have from it
      def self.source_of(article)
        title = article.title
        { whole: "#{title.delete_suffix('.')}. #{article.abstract}", article_id: article.id, title:, year: article.year, journal: article.venue, pmid: article.facets["pmid"] }
      end

      # Memories of one article are one source
      def source_id = article_id || id

      # @return [String] all that a number in a claim can be from
      def all_said = "#{title} #{year} #{text} #{whole}"

      # What this memory says about something: an article's title and closest sentences, anything else whole
      #
      # @param count [Integer] how many sentences; with more than one the article's last as well, where the conclusion is
      def excerpt(wanted, count = 2)
        return text unless kind == "article"

        chosen = Text.closest(abstract, wanted, count)
        ending = conclusion if count > 1
        chosen << ending if ending && !chosen.include?(ending)
        [ title.sub(/(?<![.?!])\z/, "."), *chosen ].join(" ")
      end

      # @return [String, nil] the last sentence that is about the study
      def conclusion = Text.sentences(abstract).reverse.find { !it.match?(/regist|clinicaltrials|copyright|©/i) }

      # The one sentence a claim rests on. A title only when the abstract has nothing of it.
      def sentence(wanted)
        return text unless kind == "article"

        best = Text.closest(abstract, wanted, 1).first
        best && Text.shared(best, wanted) >= Text.shared(title, wanted) / 2 ? best : title
      end

      # @param quote [String] words of this memory, see Text.plain
      # @return [String] the sentences that have them, or what it says itself
      def sentence_with(quote)
        return text unless kind == "article"

        start = quote.split.first(6).join(" ")
        found = [ *Text.sentences(abstract), title ].find { Text.plain(it).include?(start) }
        Text.shorten(found || sentence(quote), 600)
      end

      # @param claim [String] what cites this memory
      # @param quote [String, nil] the words of it that were found to say so
      # @return [String] what is shown with the citation
      def passage(claim, quote) = quote ? sentence_with(quote) : Text.shorten(sentence(claim), 600)

      # @return [String] one line of a robot's prompt
      def line(wanted, count = 2, max: 700)
        source = [ year, journal && Text.shorten(journal, 40) ].compact.join(", ")
        "[#{id}] (#{source}) #{Text.shorten(excerpt(wanted, count), max)}"
      end

      # @param wanted [String] the claim that cites it, or the question
      # @return [Hash] for the page
      def card(wanted) = to_h.except(:text, :whole).merge(sentence: passage(wanted, nil))

      private

      def abstract = text.delete_prefix(title.to_s.delete_suffix(".")).sub(/\A[.\s]+/, "")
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
          fresh = found.uniq(&:id).to_h { [ it.id, it ] }.except(*@items.keys)
          @items.merge!(fresh)
          fresh.values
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
