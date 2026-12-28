# frozen_string_literal: true

module Htmseek
  class Observatory
    # The tree of the headings: the tags that are terms of a vocabulary. An article with two headings of a branch counts
    # once in the branch, so what is below a heading may add up to more than it.
    module Headings
      ROOT = "all"

      module_function

      # @param headings [Hash{Dataset::Tag => Array<Integer>}] articles of each heading
      # @return [Array<Hash>] every heading and every branch above one: id: its path;
      #   up: the path above; depth:; tag: the tag's id when articles have the heading
      #   itself; from:, to: its place between 0 and 1, inside the place of the one above,
      #   shared out by the articles of the headings beside it
      def tree(headings)
        nodes = branches(headings)
        below = nodes.keys.reject(&:empty?).group_by { it[0...-1] }
        place([], nodes, below, 0.0, 1.0)
      end

      # @return [Hash{Array<String> => Hash}] articles: and tag: of every heading
      #   and every branch above one, by its path
      def branches(headings)
        nodes = { [] => { articles: [], tag: nil } }
        headings.each do |tag, articles|
          levels = tag.levels
          paths(levels).each { (nodes[it] ||= { articles: [], tag: nil })[:articles] |= articles }
          nodes[levels][:tag] = tag.id
        end
        nodes
      end

      # @return [Array<Array<String>>] the path itself and all above it, the root first
      def paths(levels) = (0..levels.size).map { levels.first(it) }

      # @param path [Array<String>]
      # @param nodes [Hash{Array<String> => Hash}] see .branches
      # @param below [Hash{Array<String> => Array<Array<String>>}] the paths right below each
      # @return [Array<Hash>] the rows of the path and of all below it
      def place(path, nodes, below, from, to)
        tag, articles = nodes[path].values_at(:tag, :articles)
        children = largest_first(below.fetch(path, []), nodes)
        placed   = children.keys.zip(parts(children.values, from, to)).flat_map { |child, part| place(child, nodes, below, *part) }
        [ { **title(path), tag:, articles:, children: children.size, from: from.round(6), to: to.round(6) }, *placed ]
      end

      # @return [Hash{Array<String> => Integer}] paths and how many articles each
      #   has; those with as many by name
      def largest_first(paths, nodes)
        paths.map { [ it, nodes[it][:articles].size ] }.sort_by { |path, size| [ -size, path.last ] }.to_h
      end

      # Shares out what is between two places
      #
      # @param sizes [Array<Integer>]
      # @return [Array<Array(Float, Float)>] start and end of each part
      def parts(sizes, from, to)
        whole = sizes.sum
        stops = sizes.reduce([ from ]) { |found, size| found << (found.last + ((to - from) * size / whole)) }
        stops.each_cons(2).to_a
      end

      # @return [Hash] id:, up:, name:, depth:
      def title(path)
        return { id: ROOT, up: nil, name: "All headings", depth: 0 } if path.empty?

        *above, last = path
        { id: path.join(":"), up: above.empty? ? ROOT : above.join(":"), name: words(last), depth: path.size }
      end

      def words(level) = level.tr("-", " ").sub(/\A[[:lower:]]/, &:upcase)
    end
  end
end
