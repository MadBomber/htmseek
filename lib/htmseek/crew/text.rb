# frozen_string_literal: true

require_relative "numbers"

module Htmseek
  module Crew
    # Reading text without a model: its sentences, the words that carry the
    # meaning, its numbers, and which sentence is closest to a claim.
    module Text
      STOPWORDS = %w[a about after all also an and any are as at be been between but by can change changed common did do does for found from had has have
                     how in into is it its many may more most no not number of on one or other people research say says show shown some studied studies
                     study such than that the their them there these they this those to used using was were what when where which who why will
                     with within would article articles memory paper papers].to_h { [ it, true ] }.freeze
      NONE = [].freeze # words that the domain adds to these, see Briefing#ignored
      # A period after one of these does not end a sentence
      SHORT     = /\b(?:e\.g|i\.e|vs|al|cf|approx|Dr|Fig|No|St|spp?)\.\z/i
      SENTENCE  = /.+?[.!?]["”)*]*(?:\s*\[[^\[\]]+\])*(?=\s+[A-Z0-9“"(*]|\s*\z)|.+\z/m

      module_function

      # @return [Array<String>] citations after a full stop belong to the sentence before them
      def sentences(text)
        parts = text.to_s.scan(SENTENCE).map(&:strip)
        parts.chunk_while { |before, _| before.match?(SHORT) }.map { it.join(" ") }.reject(&:empty?)
      end

      # @param ignored [Array<String>] the domain's own words that carry no meaning
      # @return [Array<String>] the words that matter, without their endings, each once
      def words(text, ignored = NONE)
        text.to_s.downcase.scan(/[\p{L}\p{N}][\p{L}\p{N}'-]*/).reject { STOPWORDS[it] || ignored.include?(it) || it.size < 2 }.map { stem(it) }.uniq
      end

      # "Drugs" and "drug", "studies" and "study" are one word. No more than that.
      def stem(word) = word.delete_suffix("'s").sub(/ies\z/, "y").sub(/(?<=[^su])s\z/, "")

      # @return [Array<String>] numbers as digits, "1,093" as "1093" and "75.0" as "75"
      def numbers(text, numbered = Numbers::NAMED) = Numbers.digits(text, numbered)

      # "Twenty-seven participants" has 27 in it. Abstracts write numbers out where a sentence begins.
      #
      # @return [Array<String>]
      def spelled(text) = Numbers.spelled(text)

      # @return [String] letters and numbers only, to compare what was copied with where it is from
      def plain(text) = text.to_s.downcase.gsub(/[^\p{L}\p{N}]+/, " ").strip

      # @return [Boolean] whether half of the longer words of +claim+ are in +passage+, whatever their endings
      def akin?(claim, passage)
        said = beginnings(claim)
        said.any? && (said & beginnings(passage)).size * 2 >= said.size
      end

      # @return [Array<String>] the first five letters of each longer word
      def beginnings(text) = plain(text).scan(/\p{L}{5,}/).map { it[0, 5] }.uniq

      # What a robot calls the subject, in no more words than the question has: asked about
      # leukemia, it would count only "acute myeloid leukemia", and nobody would know.
      #
      # @return [String] +subject+ as it is when the question has none of its words
      def as_asked(subject, question, ignored = NONE)
        known   = words(question, ignored)
        subject = subject.to_s
        kept    = subject.split.select { |word| words(word, ignored).intersect?(known) }
        kept.empty? ? subject : kept.join(" ")
      end

      # The sentences of a text that share most with some words, in the order of the text
      #
      # @param wanted [String] a question, a search or a claim
      # @param numbered [Regexp] names that a number is a part of
      # @return [Array<String>]
      def closest(text, wanted, count = 1, numbered: Numbers::NAMED, ignored: NONE)
        parts = sentences(text)
        best  = parts.each_index.max_by(count) { |place| [ nearness(parts[place], wanted, numbered, ignored), -place ] }
        parts.values_at(*best.sort)
      end

      # @return [Integer] words that a sentence shares with +wanted+; two more for each number
      def nearness(sentence, wanted, numbered = Numbers::NAMED, ignored = NONE)
        (words(sentence, ignored) & words(wanted, ignored)).size + (2 * (numbers(sentence, numbered) & numbers(wanted, numbered)).size)
      end

      # The part of a long text that is nearest to some words: the closest
      # sentence and those around it, as many as there is room for
      #
      # @param room [Integer] characters
      # @param reading [Hash] numbered: and ignored:, as for #closest
      # @return [String] the text itself when there is room for it
      def around(text, wanted, room, **reading)
        return text if text.size <= room

        parts = sentences(text)
        sizes = parts.map(&:size)
        from  = to = parts.index(closest(text, wanted, 1, **reading).first)
        centre, size = from, sizes[from]
        while (place = [ from - 1, to + 1 ].select { it >= 0 && size + sizes.fetch(it, room) < room }.min_by { (it - centre).abs })
          size += sizes[place] + 1
          from, to = [ from, place ].min, [ to, place ].max
        end
        shorten(parts[from..to].join(" "), room)
      end

      # @return [Float] share of +wanted+'s words that are in +text+
      def shared(text, wanted, ignored = NONE)
        keys = words(wanted, ignored)
        keys.empty? ? 0.0 : (words(text, ignored) & keys).size.fdiv(keys.size)
      end

      # @param some [Array<String>] words, as from #words
      # @return [Boolean] whether there are some, and all of them are among +words+
      def within?(some, words) = some.any? && (some - words).empty?

      def shorten(text, max) = text.length > max ? "#{text[0, max - 1].rstrip}…" : text
      def list(items) = items.size < 2 ? items.join : "#{items[..-2].join(', ')} and #{items.last}"

      # @return [String] the first +most+ of some names, and how many more there are
      def some(names, most)
        more = names.size - most
        "#{names.first(most).join(', ')}#{" and #{more} more" if more.positive?}"
      end

      def plural(number, one, many = "#{one}s") = "#{number} #{number == 1 ? one : many}"
    end
  end
end
