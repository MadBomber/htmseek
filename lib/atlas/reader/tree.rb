# frozen_string_literal: true

module Atlas
  class Reader
    # The tags as the tree their names make
    class Tree
      # @param data [Dataset]
      # @param facts [#terms] see Reader::Facts
      def initialize(data, facts)
        @tags  = data.tags
        @facts = facts
      end

      # Where a tag is
      #
      # @param tag [Dataset::Tag]
      # @return [Hash] path: each level from the top, children:, siblings:, term: what MeSH says of the tag
      def place(tag)
        name  = tag.name
        paths = TagPath.levels(name)
        terms = tag.mesh ? @facts.terms(paths) : {}
        {
          path: paths.map { level(it, terms) }, children: branches(name, tag), siblings: branches(paths[-2], tag),
          term: terms[name]&.slice(:code, :synonyms, :elsewhere)
        }
      end

      # The nearest used tags below a place in the tree. A level no article has as its tag is passed through.
      #
      # @param path [String] '' for the top
      # @return [Array<Dataset::Tag>] those with the most articles first
      def used_below(path)
        most_used(nearest(@tags.select { TagPath.below?(it.name, path) }, path))
      end

      private

      def level(path, terms)
        { label: terms.dig(path, :label) || TagPath.label(path), id: @tags.find { it.name == path }&.id, articles: articles_under(path) }
      end

      # @param path [String, nil] nil: there is nothing above the top
      # @param tag [Dataset::Tag] left out
      def branches(path, tag)
        return [] unless path

        (used_below(path) - [ tag ]).map { { **Briefs.branch(it, path), articles: articles_under(it.name) } }
      end

      # @param tags [Array<Dataset::Tag>] all below +path+
      # @return [Array<Dataset::Tag>] without those below another of them
      def nearest(tags, path)
        names = tags.to_set(&:name)
        tags.reject { names.intersect?(TagPath.between(it.name, path)) }
      end

      def most_used(tags) = tags.sort_by { [ -it.article_ids.size, it.name ] }

      def articles_under(path) = @tags.select { TagPath.within?(it.name, path) }.flat_map(&:article_ids).uniq.size
    end
  end
end
