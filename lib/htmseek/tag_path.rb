# frozen_string_literal: true

module Htmseek
  # A tag's name is its path in a tree: "diseases:neoplasms:blood-cancer"
  module TagPath
    # Letters that Unicode does not take apart into a plain one and a mark
    PLAIN = { "ß" => "ss", "ø" => "o", "æ" => "ae", "œ" => "oe", "đ" => "d", "ð" => "d", "þ" => "th", "ł" => "l", "ħ" => "h", "ı" => "i" }.freeze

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
    # a source that gives a tag as it is written gets the same.
    #
    #   "Projekt/Größe"  => "projekt:grosse"      "Café au lait" => "cafe-au-lait"
    #   "plan/2026_Q1"   => "plan:2026-q1"        "日本"          => nil
    #
    # Levels are apart by / or :. Of each stay a to z and 0 to 9: accents and marks go, ß is ss, æ is ae, small letters
    # are for large ones, and - is for all else in between. Where nothing stays of a level, the path ends above it.
    #
    # @param text [String]
    # @return [String, nil] nil when nothing stays
    def fold(text)
      path = written(text).map { fold_level(it) }.take_while { !it.empty? }.join(":")
      path unless path.empty?
    end

    # @param text [String]
    # @return [Boolean] whether fold keeps every level of it
    def folds_whole?(text) = depth(fold(text).to_s) == [ written(text).size, 1 ].max

    # @return [Array<String>] the levels as they are written
    def written(text) = text.to_s.scrub("").split(%r{[/:]}).reject(&:empty?)

    # @param level [String]
    # @return [String] '' when nothing stays
    def fold_level(level)
      plain = level.unicode_normalize(:nfkd).gsub(/\p{Mn}/, "").downcase.gsub(Regexp.union(PLAIN.keys), PLAIN)
      plain.split(/[^a-z0-9]+/).reject(&:empty?).join("-")
    end
  end
end
