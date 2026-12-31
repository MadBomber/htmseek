# frozen_string_literal: true

require "digest"

module Htmseek
  # A tag's name is its path in a tree: "diseases:neoplasms:blood-cancer"
  module TagPath
    # Letters that Unicode does not take apart into a plain one and a mark
    PLAIN = { "ß" => "ss", "ø" => "o", "æ" => "ae", "œ" => "oe", "đ" => "d", "ð" => "d", "þ" => "th", "ł" => "l", "ħ" => "h", "ı" => "i" }.freeze

    # What a path of fold has at most: characters of a level, levels, and characters in all. Whoever files it below a
    # prefix (FreeTags) adds that: at most 60 characters and a colon more, 461. An address
    # takes 500, and PostgreSQL's index of the tags some 2,700.
    LEVEL   = 60
    LEVELS  = 10
    LONGEST = 400

    SEPARATORS = '\p{Z}\s\p{Pd}\p{Pc}'
    # A sign that says something, as in "c++"
    SIGN = /[\p{S}\p{P}&&[^#{SEPARATORS}]]/
    # What nobody sees at the ends of a level: spaces of all kinds and signs that only steer the writing
    EDGE = /\A[\p{Z}\p{Cf}\s]+|[\p{Z}\p{Cf}\s]+\z/
    # A level says something when it has a letter, a digit or a sign; an accent alone does not
    SEEN = /[\p{L}\p{N}\p{S}\p{P}]/
    # What is left when all that a path can say was taken over
    LOST = /[^a-z0-9#{SEPARATORS}]/

    module_function

    # @return [Array<String>] the path of each level, the top first: "a", "a:b", "a:b:c"
    def levels(path)
      parts = path.split(":")
      (1..parts.size).map { parts.first(it).join(":") }
    end

    # @return [Integer] how many levels; 0 for ''
    def depth(path) = path.empty? ? 0 : path.count(":") + 1

    # @return [String] a level's name in words: "blood cancer"
    def words(level) = level.tr("-", " ")

    # @return [String] the last level in words
    def label(path) = words(path[/[^:]+\z/])

    # @return [Array<String>] all levels in words
    def in_words(path) = path.split(":").map { words(it) }

    # @return [Boolean] whether +path+ is somewhere below +above+; '' is above all
    def below?(path, above) = above.empty? || path.start_with?("#{above}:")

    # @return [Boolean] whether +path+ is +branch+ or below it
    def within?(path, branch) = path == branch || path.start_with?("#{branch}:")

    # @return [Array<String>] the levels between +above+ and +path+, without these two
    def between(path, above) = levels(path)[depth(above)...-1]

    # What somebody wrote as a tag, as a path. There is no other rule for it, so plugins may ask here too:
    # a source that gives a tag as it is written gets the same. What comes out stays as it is when it is folded again.
    #
    #   "Projekt/Größe" => "projekt:grosse"      "c++"         => "c-ucedb1bac7e"
    #   "plan/2026_Q1"  => "plan:2026-q1"        "Задача-2026" => "2026-u9456162d9d"
    #
    # Levels are apart by / or :. Of each stay a to z and 0 to 9: accents go, ß is ss, æ is ae, small letters are for
    # large ones, and one - is for spaces, _ and dashes. A level that loses anything else, or is too long, gets a mark
    # worked out from all of it, so that two different ones are never one. So does what is below the last level that has room.
    #
    # @param text [String] in any encoding
    # @return [String, nil] nil when nothing is written there
    def fold(text)
      path = folded(text).map(&:first).join(":")
      path unless path.empty?
    end

    # @param text [String]
    # @return [Array<Array(String, String)>] each level of the path, and what is written there
    def folded(text)
      levels = written(text).map { [ fold_level(it), it ] }
      return levels if room?(levels, LEVELS, LONGEST)

      kept = levels.first(LEVELS - 1)
      kept.pop until room?(kept, LEVELS, LONGEST - MARK - 1)
      rest = levels.drop(kept.size).map(&:last).join("/")
      [ *kept, [ mark(rest), rest ] ]
    end

    # @param text [String]
    # @return [Boolean] whether it is too long to be read out of its path
    def cut?(text) = written(text).then { |levels| levels.size > LEVELS || levels.any? { plain(it).size > LEVEL } || !room?(levels.map { [ fold_level(it) ] }, LEVELS, LONGEST) }

    # @return [Array<String>] the levels as they are written
    def written(text) = readable(text).split(%r{[/:]}).map { it.gsub(EDGE, "") }.grep(SEEN)

    # @param level [String]
    # @return [String]
    def fold_level(level)
      kept = plain(level)
      return kept unless kept.empty? || kept.size > LEVEL || lost?(level)

      [ kept[0, LEVEL - MARK - 1].delete_suffix("-"), mark(level) ].reject(&:empty?).join("-")
    end

    MARK = 11 # characters

    # @return [String] the same for the same text, whatever its case and however its accents are put together
    def mark(text) = "u#{Digest::SHA256.hexdigest(text.downcase.unicode_normalize(:nfc))[0, MARK - 1]}"

    # @return [String] of a to z, 0 to 9 and -
    def plain(level) = latin(level).split(/[^a-z0-9]+/).reject(&:empty?).join("-")

    # @return [Boolean] whether anything of it is not in its plain form
    def lost?(level) = level.match?(SIGN) || latin(level).match?(LOST)

    # @return [String] in small letters without accents
    def latin(level) = level.unicode_normalize(:nfkd).gsub(/\p{Mn}/, "").downcase.gsub(Regexp.union(PLAIN.keys), PLAIN)

    # @param text [Object]
    # @return [String] in UTF-8, with a sign for each byte that is none
    def readable(text)
      text = text.to_s
      recoded(text) || text.dup.force_encoding(Encoding::UTF_8).scrub
    end

    # @return [String, nil] in UTF-8; nil when its encoding says nothing of its bytes, or cannot be turned into it
    def recoded(text)
      return if [ Encoding::UTF_8, Encoding::BINARY ].include?(text.encoding)

      text.encode(Encoding::UTF_8, invalid: :replace, undef: :replace)
    rescue EncodingError
      nil
    end

    # @return [Boolean] whether these levels are no more and no longer than that
    def room?(levels, most, longest) = levels.size <= most && levels.sum { it.first.size + 1 } <= longest + 1
  end
end
