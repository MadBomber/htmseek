# frozen_string_literal: true

module Htmseek
  class Reader
    # The tags as the tree their names make
    class Tree
      MOST = 100 # tags below one, and beside it, that are listed

      # @param tags [Array<Dataset::Tag>] all that are in the same first level of the tree
      # @param facts [#terms] see Reader::Facts
      # @param written [#call] paths => Hash of what is written at the levels of those that came with the documents: asked
      #   of the tags that are listed only, as there may be tens of thousands
      def initialize(tags, facts, written: ->(_paths) { {} })
        @tags    = tags
        @facts   = facts
        @written = written
      end

      # Where a tag is
      #
      # @param tag [Dataset::Tag]
      # @return [Hash] path: each level from the top, children:, siblings:, term: what its vocabulary says of the tag;
      #   children_total: and siblings_total: where there are more than the MOST that are listed
      def place(tag)
        name, vocabulary = tag.to_h.values_at(:name, :vocabulary)
        paths = TagPath.levels(name)
        terms = vocabulary ? @facts.terms(paths, vocabulary) : {}
        {
          path: paths.map { level(it, terms) }, **listed(children: name, siblings: paths[-2]) { branches(it, tag) },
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

      # @param places [Hash{Symbol => String, nil}] what a list is called => the place in the tree it is of
      # @yield [String, nil] a place
      # @yieldreturn [Array<Dataset::Tag>] its tags
      # @return [Hash] the first MOST of each list, and how many there are of one that is longer
      def listed(places)
        found = places.transform_values { yield it }
        names = @written.call(found.values.flat_map { it.first(MOST) }.map(&:name))
        found.flat_map do |list, tags|
          rows = tags.first(MOST).map { |tag| tag.name.then { { **Briefs.branch(tag.with(names: names[it]), places[list]), articles: articles_under(it) } } }
          [ [ list, rows ], *([ [ :"#{list}_total", tags.size ] ] if tags.size > MOST) ]
        end.to_h
      end

      def level(path, terms)
        { label: terms.dig(path, :label) || TagPath.label(path), id: named[path]&.id, articles: articles_under(path) }
      end

      # @param path [String, nil] nil: there is nothing above the top
      # @param tag [Dataset::Tag] left out, as is what no article has, nor anything below it
      # @return [Array<Dataset::Tag>]
      def branches(path, tag)
        return [] unless path

        used_below(path).reject { it.id == tag.id || articles_under(it.name).zero? }
      end

      def tags_below(path) = @tags.select { TagPath.below?(it.name, path) }

      def most_used(tags) = tags.sort_by { [ -it.article_ids.size, it.name ] }

      def articles_under(path) = under[path].size

      # @return [Hash{String => Dataset::Tag}] by name
      def named = @named ||= @tags.index_by(&:name)

      # Worked out once for all of them: with thousands of tags, a look through all for each of them is too many
      #
      # @return [Hash{String => Set<Integer>}] each place in the tree => the documents filed there or below
      def under
        @under ||= @tags.each_with_object(Hash.new { |all, path| all[path] = Set.new }) do |tag, all|
          ids = tag.article_ids
          TagPath.levels(tag.name).each { all[it].merge(ids) } if ids.any?
        end
      end
    end
  end
end
