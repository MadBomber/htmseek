# frozen_string_literal: true

module Htmseek
  # Finds the names of entities in a text. The page makes elements of the
  # pieces, so no markup is made here.
  module Mentions
    # A name this short is an abbreviation ("AS", "ID"), which is a common word in small letters
    ABBREVIATION = 4

    module_function

    # @param text [String]
    # @param names [Hash{String => Integer}] name => entity id; of two entities with one name the first counts
    # @return [Array<Array>] the text in pieces: [text] or [text, entity id]. At any place the longest name wins.
    #
    # @example
    #   Mentions.split('Cytarabine treats leukemia', { 'leukemia' => 1 }) # => [['Cytarabine treats '], ['leukemia', 1]]
    def split(text, names)
      exact, loose = names.reject { |name, _| name.strip.size < 2 }.partition { |name, _| name.size <= ABBREVIATION }
      exact = first_of(exact)
      loose = first_of(loose.map { |name, id| [ name.downcase, id ] })
      return [ [ text ] ] if exact.empty? && loose.empty?

      pieces(text, pattern(exact.keys, loose.keys)) { exact[it] || loose[it.downcase] }
    end

    # @return [Hash] the pairs, the first of those with one key
    def first_of(pairs) = pairs.reverse.to_h

    # @return [Regexp] any of the names as whole words, tried from the longest
    def pattern(exact, loose)
      names = (exact.map { [ it, exactly(it) ] } + loose.map { [ it, loosely(it) ] }).sort_by { |name, _| -name.size }
      /(?<![[:alnum:]])(?:#{names.map(&:last).join("|")})(?![[:alnum:]])/
    end

    # An abbreviation after a hyphen ("Chef-ID", "non-DS") is part of another name
    def exactly(name) = "(?<![[:alnum:]]-)#{Regexp.escape(name)}"
    def loosely(name) = "(?i:#{Regexp.escape(name)})"

    # @yieldparam found [String] what the pattern matched
    # @yieldreturn [Integer] the entity
    def pieces(text, pattern)
      parts = []
      at    = 0
      while (match = pattern.match(text, at))
        start, ending = match.offset(0)
        found = match[0]
        parts << [ text[at...start] ] if start > at
        parts << [ found, yield(found) ]
        at = ending
      end
      parts << [ text[at..] ] if at < text.size
      parts
    end
  end
end
