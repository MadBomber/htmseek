# frozen_string_literal: true

module Htmseek
  class Observatory
    # Entities that articles name together, for a ring grouped by type
    module Ring
      SIZE = 54
      FEW  = 5 # with no more articles than this nothing counts as everywhere

      module_function

      # @param slice [Slice]
      # @param limit [Integer] entities around the ring
      # @param shared [Integer] articles that two must share to be joined
      # @return [Hash] nodes:, links: { a:, b:, articles: }, everywhere: those left out
      def of(slice, limit: SIZE, shared: 2)
        everywhere, others = apart(slice)
        links = links(others, shared)
        nodes = tied(others, links, limit)
        { nodes: nodes.map(&:row).sort_by { [ it[:type], -it[:articles].size, it[:name] ] },
          links: links_among(links, nodes.map(&:id)),
          everywhere: everywhere.map { { id: it.id, name: it.name, count: it.size } } }
      end

      # @return [Array(Array<Naming>, Array<Naming>)] the entities that are named nearly everywhere, and the others
      def apart(slice)
        few = slice.articles.size <= FEW
        slice.namings.partition { !few && slice.everywhere?(it.size) }
      end

      # @param namings [Array<Naming>]
      # @return [Array<Hash>] a:, b:, articles:, for each two that share enough articles
      def links(namings, shared)
        own = namings.select { it.size >= shared }.map { [ it.id, it.article_ids ] }
        all = own.combination(2).map { |(one, mine), (other, theirs)| { a: one, b: other, articles: mine & theirs } }
        all.select { it[:articles].size >= shared }
      end

      # @return [Array<Naming>] the entities with a link: the most named, then the most tied
      def tied(namings, links, limit)
        ties = links.flat_map { it.values_at(:a, :b) }.tally
        namings.select { ties.key?(it.id) }.max_by(limit) { |naming| naming.rank.insert(1, ties[naming.id]) }
      end

      def links_among(links, ids) = links.select { (it.values_at(:a, :b) - ids).empty? }
    end
  end
end
