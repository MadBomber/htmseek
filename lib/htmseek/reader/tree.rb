# frozen_string_literal: true

module Htmseek
  class Reader
    # The tags as the tree their names make
    class Tree
      # @param tags [Array<Dataset::Tag>] all that are in the same first level of the tree
      # @param facts [#terms] see Reader::Facts
      def initialize(tags, facts)
        @tags  = tags
        @facts = facts
      end

      # Where a tag is
      #
      # @param tag [Dataset::Tag]
      # @return [Hash] path: each level from the top, children:, siblings:, term: what its vocabulary says of the tag
      def place(tag)
        name, vocabulary = tag.to_h.values_at(:name, :vocabulary)
        paths = TagPath.levels(name)
        terms = vocabulary ? @facts.terms(paths, vocabulary) : {}
        {
          path: paths.map { level(it, terms) }, children: branches(name, tag), siblings: branches(paths[-2], tag),
          term: terms[name]&.slice(:code, :synonyms, :elsewhere).presence
        }
      end

      # The nearest used tags below a place in the tree. A level no article has as its tag is passed through.
      #
      # @param path [String] '' for the top
      # @return [Array<Dataset::Tag>] those with the most articles first
      def used_below(path)
        below = tags_below(path)
        names = below.to_set(&:name)
        most_used(below.reject { names.intersect?(TagPath.between(it.name, path)) })
      end

      private

      def level(path, terms)
        { label: terms.dig(path, :label) || TagPath.label(path), id: @tags.find { it.name == path }&.id, articles: articles_under(path) }
      end

      # @param path [String, nil] nil: there is nothing above the top
      # @param tag [Dataset::Tag] left out, as is what no article has, nor anything below it
      def branches(path, tag)
        return [] unless path

        used_below(path).reject { it.id == tag.id }.map { { **Briefs.branch(it, path), articles: articles_under(it.name) } }.reject { it[:articles].zero? }
      end

      def tags_below(path) = @tags.select { TagPath.below?(it.name, path) }

      def most_used(tags) = tags.sort_by { [ -it.article_ids.size, it.name ] }

      def articles_under(path) = @tags.select { TagPath.within?(it.name, path) }.flat_map(&:article_ids).uniq.size
    end
  end
end
