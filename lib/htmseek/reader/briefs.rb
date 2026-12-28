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
    end
  end
end
