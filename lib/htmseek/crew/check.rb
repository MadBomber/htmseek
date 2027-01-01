# frozen_string_literal: true

require_relative "text"

module Htmseek
  module Crew
    # What the skeptic wrote about one claim, read by a program. The skeptic
    # takes the claim apart and copies, for each part, the words of the source
    # that say it. A verdict of "supported" stands only if every part has such
    # words and they are really in the source: a model without time to think
    # agrees too easily, but it cannot invent a quotation unnoticed.
    #
    # verdict: supported, partly or unsupported; quotes: source => words copied from it;
    # answers: false when it said that the claim does not answer the question;
    # loose: it said "supported", and only the copying went wrong; or it says it saw no source, and there was one
    Check = Data.define(:verdict, :why, :fixed, :quotes, :answers, :loose) do
      # @param reply [String] what the skeptic wrote; see Skeptic::PROMPT
      # @param sources [Hash{Integer, String => String}] id or "chart 1" => all of its text
      # @return [Check, nil] nil when there is no verdict in it
      def self.read(reply, sources) = Reading.new(reply, sources).check

      # @param reply [String] of a strict reader; see Skeptic::STRICT
      # @return [Hash, nil] why: and fixed: when it calls the sentence wrong
      def self.fault(reply)
        return unless reply.match?(/^\W*verdict\W+wrong\b/i)

        why, fixed = %w[problem fixed].map { |label| reply[/^\W*#{label}\b\W*?[:|]\s*(.+)/i, 1]&.strip }
        { why:, fixed: Reading.told(fixed) }
      end

      def supported? = verdict == "supported"
      # Whether the sources say it, and it answers the question
      def holds?     = supported? && answers
      # It saw nothing to show for its verdict, whichever it was
      def unproven?  = loose && verdict == "unsupported"
    end

    # One row of the skeptic's table: a part of the claim, its source, the words copied, yes or no
    Row = Data.define(:cells) do
      # @param line [String]
      def self.of(line) = new(cells: line.split("|").map(&:strip).reject(&:empty?))

      def said = cells.last
      def yes? = said.match?(/\A\W*yes/i)
      # Whether it is one, and not the heading of the table or a remark
      def part? = cells.size > 2 && !said.match?(Reading::TITLE) && said.match?(/\A\W*(?:yes|no)\b/i)
      # The line about the question, put among the parts
      def about_question? = cells.first.match?(/\A\W*(?:it |claim )?answers?\b.*\b(?:question|asked)|\A\W*answers\W*\z/i)

      # Where the source is named: the second cell when no cell is a name
      def place  = cells[..-2].index { it.match?(Reading::NAMED) } || 1
      def source = cells[place]
      def text   = cells[0...place].join(" ").gsub(/["“”*]/, "").strip

      # @return [Array<String>] the passages it copied, see Text.plain: what is between quotation marks,
      #   in pieces where it left something out
      def words = self.class.copied(cells[(place + 1)..-2].join(" "))

      # @param copied [String] words from a source, as a model copied them
      # @return [Array<String>] see #words
      def self.copied(copied)
        quoted = copied.scan(/["“]([^"“”]+)["”]/).flatten
        quoted = [ copied ] if quoted.empty?
        quoted.flat_map { it.split(/…|\.{3}|\[[^\]]*\]/) }.map { Text.plain(it) }.reject(&:empty?)
      end
    end

    # The texts that a claim is held against
    class Passages
      # @param sources [Hash{Integer, String => String}] see Check.read
      def initialize(sources) = @texts = sources.transform_values { " #{Text.plain(it)} " }

      # @param name [String] the cell that names a source
      # @param words [Array<String>] passages, see Row#words
      # @return [Object, nil] the source that has all of the words: the one it names, or else another
      def home(name, words)
        return if words.empty?

        # A comparison may take a number from each of two charts
        one_home(name, words) || (place_of(words.max_by(&:size)) if words.all? { place_of(it) })
      end

      # @return [Object, nil] the source that has all of the words, one that is named before the others
      def one_home(name, words)
        named, others = @texts.keys.partition { name.include?(it.to_s) }
        [ *named, *others ].find { |id| words.all? { has?(id, it) } }
      end

      # @return [Object, nil] the first source that has a passage
      def place_of(passage) = @texts.keys.find { has?(it, passage) }

      def has?(id, passage) = @texts[id].include?(" #{passage} ")
    end

    # A part of a claim as the skeptic judged it. source: the one that has its words, or nil
    Part = Data.define(:text, :yes, :source, :words) do
      # @param row [Row]
      # @param passages [Passages]
      def self.of(row, passages)
        yes   = row.yes?
        words = row.words
        new(text: row.text, yes:, words:, source: (passages.home(row.source, words) if yes))
      end

      def proven? = yes && !source.nil?
      def longest = words.max_by(&:size)
    end

    # See Check.read
    class Reading
      # What starts a line. A remark is read for nothing: it has a line of its own, so that it stands on no other
      LABEL = /\A\W*(verdict|problem|fixed|answers|remark)\b\W*?\s*[:|]\s*(.+)/i
      # What it writes when it has nothing to say. Of the words that a sentence may open with as well, "No change in
      # strength was found" and "None of the 113 patients", only what stands alone or goes on like a remark.
      EMPTY = %r{\A\W*(?:\z
        | (?:n/?a|nil|empty|no\s(?:problem|fix)(?:e?s)?|not\s(?:applicable|needed)|leave\sout)(?!\w)
        | (?:none|nothing|no\schanges?|same|unchanged)
          (?:\s*(?:\z|(?!-\p{L})[^\p{L}\p{N}\s]) | \s+(?:needed|required|necessary|wrong|else|here|as|from|to\s(?:add|change|correct|fix|say))\b)
      )}ix
      BLIND = /\bno (?:source )?text\b|\b(?:not|never|no text \w+ \w+) (?:supplied|provided|given)\b/i
      # The cell that names the source
      NAMED = /\A\W*(?:source\s*)?(?:chart\s*)?\d+\W*\z/i
      # The heading of a table is no part
      TITLE = %r{yes\W*(?:/|or)\W*no}i

      def initialize(reply, sources)
        @passages = Passages.new(sources)
        @labels   = {}
        @parts    = []
        reply.to_s.each_line(chomp: true) { read(it) }
      end

      # @param value [String, nil] what stands after a label
      # @return [String, nil] nil when that is nothing, or says that there is nothing
      def self.told(value) = value.to_s.then { it.gsub(/\A[*\s]+|[*\s]+\z/, "") unless it.match?(EMPTY) }

      # @return [String, nil] supported, partly or unsupported
      def self.verdict_in(text) = text.match?(/unsupported|not supported/i) ? "unsupported" : text[/supported|partly/i]&.downcase

      # @return [Check, nil]
      def check
        return if said.nil?

        Check.new(verdict:, why: (why unless verdict == "supported"), fixed: label("fixed"), quotes:, answers: !raw("answers").match?(/\A\W*no\b/i), loose: loose?)
      end

      private

      def read(line)
        name, value = line.match(LABEL)&.captures
        return note(name.downcase, value.strip) if name

        row = Row.of(line)
        return unless row.part?

        row.about_question? ? note("answers", row.said) : @parts << Part.of(row, @passages)
      end

      # The first of a label counts
      def note(name, value) = @labels[name] ||= value

      def raw(name)   = @labels[name].to_s
      def label(name) = self.class.told(raw(name))

      # @return [String, nil] the verdict it wrote
      def said = self.class.verdict_in(raw("verdict"))

      # @return [String] the verdict that its parts bear out
      def verdict
        proven = @parts.count(&:proven?)
        return "unsupported" if said == "unsupported" || proven.zero?

        said == "supported" && proven == @parts.size ? "supported" : "partly"
      end

      # It agrees with all, and only the copying went wrong; or it says it saw no source
      def loose? = (said == "supported" && verdict != "supported" && @parts.all?(&:yes)) || raw("problem").match?(BLIND)

      def why = label("problem") || unproven&.then { "Its sources do not say this: #{it.delete_suffix('.')}." } || "Its sources do not say all of this."

      # @return [String, nil] the first part that no source has
      def unproven = @parts.reject(&:proven?).map(&:text).find { !it.empty? }

      # @return [Hash] source => the longest of the words copied from it
      def quotes = @parts.select(&:proven?).group_by(&:source).transform_values { |parts| parts.map(&:longest).max_by(&:size) }
    end
  end
end
