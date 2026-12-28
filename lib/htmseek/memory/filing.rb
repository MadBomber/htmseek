# frozen_string_literal: true

require_relative "../free_tags"

module Htmseek
  module Memory
    # Which tags the terms of a document are. A term of a list is the tag that HTM has for it, one of an
    # open vocabulary is made into a tag. Anything else is no tag.
    module Filing
      module_function

      # @param terms [Array<Hash>] "vocabulary" and "code" of each
      # @return [Array<String>] names of tags
      def paths(terms) = headings(terms).map(&:path) | terms.filter_map { FreeTags.path(it) }

      # @param terms [Array<Hash>]
      # @return [Array<HTM::Models::VocabularyTerm>] those of lists that HTM has
      def headings(terms) = terms.map { it.values_at("code", "vocabulary") }.filter_map { |code, list| HTM::TagVocabulary.heading(code, list) unless FreeTags.vocabulary(list) }
    end
  end
end
