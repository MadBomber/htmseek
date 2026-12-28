# frozen_string_literal: true

module Htmseek
  class Reader
    # A thing in a few words, for the lists in the drawer
    module Briefs
      module_function

      def article(article) = { id: article.id, name: article.title, year: article.year, venue: article.venue, topic: article.topic }
      def entity(entity)   = { id: entity.id, name: entity.name, type: entity.type }
      def tag(tag)         = { id: tag.id, name: tag.label, vocabulary: tag.vocabulary, path: TagPath.in_words(tag.name) }
      def topic(topic)     = { id: topic.id, name: topic.name, size: topic.article_ids.size }

      # @param above [String] a place in the tree
      # @return [Hash] via: the levels passed through to reach the tag from there
      def branch(tag, above)
        name = tag.name
        { id: tag.id, name: tag.label, via: TagPath.between(name, above).map { TagPath.label(it) } }
      end
    end
  end
end
