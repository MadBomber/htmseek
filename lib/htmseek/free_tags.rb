# frozen_string_literal: true

require_relative "tag_path"

module Htmseek
  # The tags that come with the documents, of vocabularies to which anybody may add a term
  # (Vocabulary#open). Nobody lists them, so they are known by what they begin with: whatever
  # is within the prefix of such a vocabulary is a document's, and nothing else may be there.
  module FreeTags
    module_function

    # @return [Array<Vocabulary>]
    def vocabularies = Htmseek.registry.vocabularies.select(&:open)

    # @param name [String, nil] of any vocabulary
    # @return [Vocabulary, nil] nil also for one that is not open
    def vocabulary(name) = vocabularies.find { it.name == name }

    # @param path [String] of a tag
    # @return [Vocabulary, nil] the one it is of
    def owner(path) = vocabularies.find { TagPath.within?(path, it.prefix) }

    # @param path [String] of a tag
    # @return [Boolean] whether it is one of these, or has any of them below it
    def touch?(path) = vocabularies.any? { TagPath.within?(path, it.prefix) || TagPath.below?(it.prefix, path) }

    # @param term [Hash] "vocabulary" and "code", the tag as it is written in the document
    # @return [String, nil] its path; nil when nothing of it can be one, or the vocabulary is not open
    def path(term)
      prefix = vocabulary(term["vocabulary"])&.prefix or return
      TagPath.fold(term["code"])&.then { "#{prefix}:#{it}" }
    end

    # What could not be filed as it is written
    #
    # @param terms [Array<Term>]
    # @return [Array<String>] a sentence each
    def notes(terms)
      codes = terms.select { vocabulary(it.vocabulary) }.map { it.code.to_s }.uniq.reject { TagPath.folds_whole?(it) }
      codes.map do |code|
        path = TagPath.fold(code)
        path ? %(The tag "#{code}" is filed as "#{path}": what follows has no letter of a to z and no digit.) : %(The tag "#{code}" was left out: it has no letter of a to z and no digit.)
      end
    end

    # @param column [Object] with the names of tags, as Sequel has it
    # @return [Object] SQL that is true for these tags; false when no vocabulary is open
    def among(column) = vocabularies.map { |own| own.prefix.then { Sequel.|({ column => it }, Sequel.like(column, "#{it}:%")) } }.reduce(:|) || Sequel.lit("false")

    # @param rows [Array<Hash>] of tags: name: and vocabulary:
    # @return [Array<Hash>] these have their vocabulary too
    def named(rows)
      return rows if vocabularies.empty?

      rows.map { it[:vocabulary] ? it : { **it, vocabulary: owner(it[:name])&.name } }
    end
  end
end
