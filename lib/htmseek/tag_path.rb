# frozen_string_literal: true

module Htmseek
  # A tag's name is its path in a tree: "diseases:neoplasms:blood-cancer"
  module TagPath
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
  end
end
