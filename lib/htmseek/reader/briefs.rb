# frozen_string_literal: true

module Htmseek
  class Reader
    # A thing in a few words, for the lists in the drawer
    module Briefs
      module_function

      def article(article) = { id: article.id, name: article.title, year: article.year, venue: article.venue }
      def entity(entity)   = { id: entity.id, name: entity.name, type: entity.type }
      def tag(tag)         = { id: tag.id, name: tag.label, vocabulary: tag.vocabulary, path: tag.words }

      # @param above [String] a place in the tree
      # @return [Hash] via: the levels passed through to reach the tag from there
      def branch(tag, above)
        *via, name = tag.words.drop(TagPath.depth(above))
        { id: tag.id, name:, via: }
      end

      # @param names [Hash{String => Array<String>}] what is written at the levels of the tags that have it
      # @return [Hash] the same, in the words that were written
      def listed(tag, above, names) = branch(tag.with(names: names[tag.name]), above)
    end
  end
end
